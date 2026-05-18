USE RikkeiClinic_SS14_BT01_DB;

DROP PROCEDURE IF EXISTS ExecuteOneTouchPayment;

DELIMITER //

CREATE PROCEDURE ExecuteOneTouchPayment(
    IN p_patient_id INT,
    IN p_amount DECIMAL(18,2),
    OUT p_message VARCHAR(255)
)
BEGIN
    DECLARE v_wallet_balance DECIMAL(18,2);
    DECLARE v_wallet_status VARCHAR(20);

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        SET p_message = 'Hệ thống lỗi: Giao dịch thanh toán đã được hủy và hoàn nguyên.';
    END;

    START TRANSACTION;

    IF p_amount <= 0 THEN
        BEGIN
            ROLLBACK; -- Hoàn tác ngay
            SET p_message = 'Lỗi: Số tiền thanh toán phải lớn hơn 0.';
        END;

    ELSE
        SELECT balance, status INTO v_wallet_balance, v_wallet_status
        FROM Wallets
        WHERE patient_id = p_patient_id;

        IF v_wallet_balance IS NULL THEN
            BEGIN
                ROLLBACK;
                SET p_message = 'Lỗi: Bệnh nhân chưa kích hoạt hoặc không có ví điện tử.';
            END;
            
        ELSEIF v_wallet_status = 'Inactive' THEN
            BEGIN
                ROLLBACK;
                SET p_message = 'Lỗi: Ví điện tử của bệnh nhân hiện đang bị khóa.';
            END;

        ELSEIF v_wallet_balance < p_amount THEN
            BEGIN
                ROLLBACK;
                SET p_message = 'Lỗi: Số dư ví không đủ để thanh toán.';
            END;

        ELSE
            BEGIN
                UPDATE Wallets 
                SET balance = balance - p_amount 
                WHERE patient_id = p_patient_id;

                UPDATE Patient_Invoices 
                SET total_due = total_due - p_amount 
                WHERE patient_id = p_patient_id;

                COMMIT;
                SET p_message = 'Thanh toán thành công qua tính năng một chạm.';
            END;
        END IF;
    END IF;

END //

DELIMITER ;

SET @payment_status_msg = '';

-- CASE 1: Giao dịch hợp lệ
CALL ExecuteOneTouchPayment(1, 200000.00, @payment_status_msg);
SELECT @payment_status_msg AS 'Result_Case_1';

SELECT * FROM Wallets WHERE patient_id = 1;
SELECT * FROM Patient_Invoices WHERE patient_id = 1;

-- CASE 2: Không đủ số dư ví
CALL ExecuteOneTouchPayment(1, 400000.00, @payment_status_msg);
SELECT @payment_status_msg AS 'Result_Case_2';

SELECT * FROM Wallets WHERE patient_id = 1;
SELECT * FROM Patient_Invoices WHERE patient_id = 1;

-- CASE 3: Số tiền thanh toán âm
CALL ExecuteOneTouchPayment(1, -50000.00, @payment_status_msg);
SELECT @payment_status_msg AS 'Result_Case_3';

SELECT * FROM Wallets WHERE patient_id = 1;
SELECT * FROM Patient_Invoices WHERE patient_id = 1;
