-- Paperless Scholarship Disbursement Management System for PMSSS
-- MySQL 8.0. Run in a fresh database using MySQL Workbench.
-- Table definitions reconstructed from the Phase 2/3 schema inventory.
-- The Phase 4 routines are transcribed from the project report.
CREATE DATABASE IF NOT EXISTS pmsss_project CHARACTER SET utf8mb4;
USE pmsss_project;

CREATE TABLE STUDENT (
  Student_ID VARCHAR(20) PRIMARY KEY,
  Full_Name VARCHAR(120) NOT NULL,
  DOB DATE NOT NULL,
  Email VARCHAR(254) NOT NULL UNIQUE,
  Mobile_No VARCHAR(20) NOT NULL UNIQUE,
  Domicile_State VARCHAR(80) NOT NULL,
  Category VARCHAR(40) NOT NULL,
  Family_Income DECIMAL(12,2) NOT NULL CHECK (Family_Income >= 0)
) ENGINE=InnoDB;

CREATE TABLE ACADEMIC_YEAR (
  Academic_Year_ID VARCHAR(20) PRIMARY KEY,
  Year_Label VARCHAR(30) NOT NULL UNIQUE,
  Start_Date DATE NOT NULL,
  End_Date DATE NOT NULL,
  Status VARCHAR(20) NOT NULL,
  CHECK (End_Date > Start_Date)
) ENGINE=InnoDB;

CREATE TABLE INSTITUTE (
  Institute_ID VARCHAR(20) PRIMARY KEY,
  Institute_Name VARCHAR(150) NOT NULL,
  Institute_Type VARCHAR(40) NOT NULL,
  City VARCHAR(80) NOT NULL,
  State VARCHAR(80) NOT NULL,
  AISHE_Code VARCHAR(30) NOT NULL UNIQUE,
  Approval_Status VARCHAR(20) NOT NULL
) ENGINE=InnoDB;

CREATE TABLE PROGRAMME (
  Programme_ID VARCHAR(20) PRIMARY KEY,
  Programme_Name VARCHAR(120) NOT NULL,
  `Level` VARCHAR(40) NOT NULL,
  Duration INT NOT NULL CHECK (Duration > 0),
  Stream VARCHAR(80) NOT NULL
) ENGINE=InnoDB;

CREATE TABLE ENROLLMENT (
  Enrollment_ID VARCHAR(20) PRIMARY KEY,
  Student_ID VARCHAR(20) NOT NULL,
  Institute_ID VARCHAR(20) NOT NULL,
  Programme_ID VARCHAR(20) NOT NULL,
  Admission_No VARCHAR(40) NOT NULL,
  Admission_Date DATE NOT NULL,
  Current_Semester INT NOT NULL CHECK (Current_Semester > 0),
  Enrollment_Status VARCHAR(30) NOT NULL,
  UNIQUE (Institute_ID, Admission_No),
  FOREIGN KEY (Student_ID) REFERENCES STUDENT(Student_ID),
  FOREIGN KEY (Institute_ID) REFERENCES INSTITUTE(Institute_ID),
  FOREIGN KEY (Programme_ID) REFERENCES PROGRAMME(Programme_ID)
) ENGINE=InnoDB;

CREATE TABLE SCHOLARSHIP_APPLICATION (
  Application_ID VARCHAR(20) PRIMARY KEY,
  Student_ID VARCHAR(20) NOT NULL,
  Academic_Year_ID VARCHAR(20) NOT NULL,
  Submission_Date DATE NOT NULL,
  Application_Status VARCHAR(30) NOT NULL,
  Eligibility_Status VARCHAR(20) NOT NULL,
  Remarks TEXT,
  UNIQUE (Student_ID, Academic_Year_ID),
  FOREIGN KEY (Student_ID) REFERENCES STUDENT(Student_ID),
  FOREIGN KEY (Academic_Year_ID) REFERENCES ACADEMIC_YEAR(Academic_Year_ID),
  CHECK (Application_Status IN ('Draft','Submitted','Under_Verification','Approved','Rejected','Cancelled')),
  CHECK (Eligibility_Status IN ('Pending','Eligible','Ineligible'))
) ENGINE=InnoDB;

CREATE TABLE DOCUMENT (
  Application_ID VARCHAR(20) NOT NULL,
  Document_ID VARCHAR(20) NOT NULL,
  Document_Type VARCHAR(50) NOT NULL,
  File_Reference VARCHAR(255) NOT NULL,
  Upload_Date DATE NOT NULL,
  Verification_Status VARCHAR(20) NOT NULL,
  PRIMARY KEY (Application_ID, Document_ID),
  FOREIGN KEY (Application_ID) REFERENCES SCHOLARSHIP_APPLICATION(Application_ID)
) ENGINE=InnoDB;

CREATE TABLE VERIFICATION (
  Verification_ID VARCHAR(20) PRIMARY KEY,
  Application_ID VARCHAR(20) NOT NULL,
  Verification_Type VARCHAR(50) NOT NULL,
  Decision VARCHAR(20) NOT NULL CHECK (Decision IN ('Pending','Verified','Rejected')),
  Verification_Date DATE,
  Remarks TEXT,
  FOREIGN KEY (Application_ID) REFERENCES SCHOLARSHIP_APPLICATION(Application_ID)
) ENGINE=InnoDB;

CREATE TABLE SCHOLARSHIP_AWARD (
  Award_ID VARCHAR(20) PRIMARY KEY,
  Application_ID VARCHAR(20) NOT NULL UNIQUE,
  Award_Date DATE NOT NULL,
  Approved_Academic_Fee DECIMAL(12,2) NOT NULL CHECK (Approved_Academic_Fee >= 0),
  Approved_Maintenance DECIMAL(12,2) NOT NULL CHECK (Approved_Maintenance >= 0),
  Award_Status VARCHAR(20) NOT NULL CHECK (Award_Status IN ('Active','Suspended','Closed','Cancelled')),
  FOREIGN KEY (Application_ID) REFERENCES SCHOLARSHIP_APPLICATION(Application_ID)
) ENGINE=InnoDB;

CREATE TABLE CLAIM (
  Claim_ID VARCHAR(20) PRIMARY KEY,
  Award_ID VARCHAR(20) NOT NULL,
  Claim_Type VARCHAR(30) NOT NULL CHECK (Claim_Type IN ('Academic_Fee','Maintenance')),
  Claim_Date DATE NOT NULL,
  Claimed_Amount DECIMAL(12,2) NOT NULL CHECK (Claimed_Amount > 0),
  Claim_Status VARCHAR(30) NOT NULL,
  FOREIGN KEY (Award_ID) REFERENCES SCHOLARSHIP_AWARD(Award_ID)
) ENGINE=InnoDB;

CREATE TABLE DISBURSEMENT (
  Claim_ID VARCHAR(20) NOT NULL,
  Disbursement_ID VARCHAR(20) NOT NULL,
  Installment_No INT NOT NULL CHECK (Installment_No > 0),
  Amount DECIMAL(12,2) NOT NULL CHECK (Amount > 0),
  Disbursement_Date DATE NOT NULL,
  Payment_Status VARCHAR(30) NOT NULL,
  Transaction_Reference VARCHAR(100) UNIQUE,
  PRIMARY KEY (Claim_ID, Disbursement_ID),
  UNIQUE (Claim_ID, Installment_No),
  CHECK (Payment_Status <> 'Successful' OR Transaction_Reference IS NOT NULL),
  FOREIGN KEY (Claim_ID) REFERENCES CLAIM(Claim_ID)
) ENGINE=InnoDB;

CREATE TABLE GRIEVANCE (
  Grievance_ID VARCHAR(20) PRIMARY KEY,
  Student_ID VARCHAR(20) NOT NULL,
  Subject VARCHAR(150) NOT NULL,
  Description TEXT NOT NULL,
  Raised_Date DATE NOT NULL,
  Priority VARCHAR(20) NOT NULL,
  Grievance_Status VARCHAR(30) NOT NULL,
  Resolution_Date DATE,
  FOREIGN KEY (Student_ID) REFERENCES STUDENT(Student_ID)
) ENGINE=InnoDB;

DELIMITER //

-- Cursor 1: application processing report
CREATE PROCEDURE cursor_application_report()
BEGIN
  DECLARE done INT DEFAULT 0;
  DECLARE a VARCHAR(20);
  DECLARE st VARCHAR(20);
  DECLARE yr VARCHAR(20);
  DECLARE stat VARCHAR(30);
  DECLARE cur CURSOR FOR
    SELECT Application_ID, Student_ID, Academic_Year_ID, Application_Status
    FROM SCHOLARSHIP_APPLICATION
    WHERE Application_Status IN ('Submitted','Under_Verification');
  DECLARE CONTINUE HANDLER FOR NOT FOUND SET done=1;
  DROP TEMPORARY TABLE IF EXISTS Application_Report;
  CREATE TEMPORARY TABLE Application_Report (
    Application_ID VARCHAR(20), Student_ID VARCHAR(20),
    Academic_Year_ID VARCHAR(20), Application_Status VARCHAR(30)
  );
  OPEN cur;
  read_loop: LOOP
    FETCH cur INTO a,st,yr,stat;
    IF done=1 THEN LEAVE read_loop; END IF;
    INSERT INTO Application_Report VALUES(a,st,yr,stat);
  END LOOP;
  CLOSE cur;
  SELECT * FROM Application_Report;
END //

-- Cursor 2: claim and disbursement report
CREATE PROCEDURE cursor_claim_report()
BEGIN
  DECLARE done INT DEFAULT 0;
  DECLARE cid VARCHAR(20);
  DECLARE aid VARCHAR(20);
  DECLARE claimed DECIMAL(12,2);
  DECLARE stat VARCHAR(30);
  DECLARE paid DECIMAL(12,2);
  DECLARE cur CURSOR FOR
    SELECT Claim_ID,Award_ID,Claimed_Amount,Claim_Status FROM CLAIM;
  DECLARE CONTINUE HANDLER FOR NOT FOUND SET done=1;
  DROP TEMPORARY TABLE IF EXISTS Claim_Report;
  CREATE TEMPORARY TABLE Claim_Report (
    Claim_ID VARCHAR(20), Award_ID VARCHAR(20),
    Claimed_Amount DECIMAL(12,2), Amount_Disbursed DECIMAL(12,2),
    Claim_Status VARCHAR(30)
  );
  OPEN cur;
  read_loop: LOOP
    FETCH cur INTO cid,aid,claimed,stat;
    IF done=1 THEN LEAVE read_loop; END IF;
    SELECT COALESCE(SUM(Amount),0) INTO paid
    FROM DISBURSEMENT WHERE Claim_ID=cid;
    INSERT INTO Claim_Report VALUES(cid,aid,claimed,paid,stat);
  END LOOP;
  CLOSE cur;
  SELECT * FROM Claim_Report;
END //

-- Procedure 1: register an application
CREATE PROCEDURE sp_register_application(
  IN p_app VARCHAR(20), IN p_student VARCHAR(20),
  IN p_year VARCHAR(20), IN p_remarks TEXT, OUT p_message VARCHAR(100))
BEGIN
  DECLARE n_student INT DEFAULT 0;
  DECLARE n_year INT DEFAULT 0;
  DECLARE EXIT HANDLER FOR SQLEXCEPTION
  BEGIN
    ROLLBACK;
    SET p_message='Application registration failed';
    RESIGNAL;
  END;
  START TRANSACTION;
  SELECT COUNT(*) INTO n_student FROM STUDENT WHERE Student_ID=p_student;
  SELECT COUNT(*) INTO n_year FROM ACADEMIC_YEAR WHERE Academic_Year_ID=p_year;
  IF n_student=0 THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Student does not exist';
  END IF;
  IF n_year=0 THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Academic year does not exist';
  END IF;
  INSERT INTO SCHOLARSHIP_APPLICATION
    (Application_ID,Student_ID,Academic_Year_ID,Submission_Date,
     Application_Status,Eligibility_Status,Remarks)
  VALUES(p_app,p_student,p_year,CURDATE(),'Submitted','Pending',p_remarks);
  COMMIT;
  SET p_message='Application registered successfully';
END //

-- Procedure 2: record a disbursement
CREATE PROCEDURE sp_record_disbursement(
  IN p_claim VARCHAR(20), IN p_disb VARCHAR(20),
  IN p_installment INT, IN p_amount DECIMAL(12,2),
  IN p_ref VARCHAR(100), OUT p_message VARCHAR(100))
BEGIN
  DECLARE EXIT HANDLER FOR SQLEXCEPTION
  BEGIN
    ROLLBACK;
    SET p_message='Disbursement could not be recorded';
    RESIGNAL;
  END;
  START TRANSACTION;
  INSERT INTO DISBURSEMENT
    (Claim_ID,Disbursement_ID,Installment_No,Amount,
     Disbursement_Date,Payment_Status,Transaction_Reference)
  VALUES(p_claim,p_disb,p_installment,p_amount,CURDATE(),'Successful',p_ref);
  COMMIT;
  SET p_message='Disbursement recorded successfully';
END //

-- Function 1: total disbursed against a claim
CREATE FUNCTION fn_total_disbursed(p_claim VARCHAR(20))
RETURNS DECIMAL(12,2) READS SQL DATA
BEGIN
  DECLARE n INT DEFAULT 0;
  DECLARE total_amt DECIMAL(12,2) DEFAULT 0;
  IF p_claim IS NULL THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Claim ID cannot be NULL';
  END IF;
  SELECT COUNT(*) INTO n FROM CLAIM WHERE Claim_ID=p_claim;
  IF n=0 THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Claim does not exist';
  END IF;
  SELECT COALESCE(SUM(Amount),0) INTO total_amt
  FROM DISBURSEMENT WHERE Claim_ID=p_claim;
  RETURN total_amt;
END //

-- Function 2: remaining scholarship award amount
CREATE FUNCTION fn_remaining_award_amount(p_award VARCHAR(20))
RETURNS DECIMAL(12,2) READS SQL DATA
BEGIN
  DECLARE n INT DEFAULT 0;
  DECLARE approved DECIMAL(12,2) DEFAULT 0;
  DECLARE paid DECIMAL(12,2) DEFAULT 0;
  IF p_award IS NULL THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Award ID cannot be NULL';
  END IF;
  SELECT COUNT(*) INTO n FROM SCHOLARSHIP_AWARD WHERE Award_ID=p_award;
  IF n=0 THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Scholarship award does not exist';
  END IF;
  SELECT Approved_Academic_Fee+Approved_Maintenance INTO approved
  FROM SCHOLARSHIP_AWARD WHERE Award_ID=p_award;
  SELECT COALESCE(SUM(d.Amount),0) INTO paid
  FROM DISBURSEMENT d JOIN CLAIM c ON d.Claim_ID=c.Claim_ID
  WHERE c.Award_ID=p_award;
  RETURN approved-paid;
END //

-- Trigger 1: validate disbursement before insert
CREATE TRIGGER trg_validate_disbursement
BEFORE INSERT ON DISBURSEMENT FOR EACH ROW
BEGIN
  DECLARE award_total DECIMAL(12,2);
  DECLARE paid_before DECIMAL(12,2);
  DECLARE n INT DEFAULT 0;
  IF NEW.Amount IS NULL OR NEW.Amount<=0 THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Disbursement amount must be positive';
  END IF;
  IF NEW.Installment_No IS NULL OR NEW.Installment_No<=0 THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Installment number must be positive';
  END IF;
  SELECT COUNT(*) INTO n FROM CLAIM WHERE Claim_ID=NEW.Claim_ID;
  IF n=0 THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Claim does not exist';
  END IF;
  SELECT sa.Approved_Academic_Fee+sa.Approved_Maintenance INTO award_total
  FROM CLAIM c JOIN SCHOLARSHIP_AWARD sa ON c.Award_ID=sa.Award_ID
  WHERE c.Claim_ID=NEW.Claim_ID;
  SELECT COALESCE(SUM(d.Amount),0) INTO paid_before
  FROM DISBURSEMENT d JOIN CLAIM c ON d.Claim_ID=c.Claim_ID
  WHERE c.Award_ID=(SELECT Award_ID FROM CLAIM WHERE Claim_ID=NEW.Claim_ID);
  IF paid_before+NEW.Amount>award_total THEN
    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Payment exceeds remaining award amount';
  END IF;
END //

-- Trigger 2: validate application approval on update
CREATE TRIGGER trg_validate_application_approval
BEFORE UPDATE ON SCHOLARSHIP_APPLICATION FOR EACH ROW
BEGIN
  IF NEW.Application_Status='Approved'
     AND (NEW.Eligibility_Status IS NULL OR NEW.Eligibility_Status<>'Eligible') THEN
    SIGNAL SQLSTATE '45000'
      SET MESSAGE_TEXT='Application cannot be approved unless eligibility is Eligible';
  END IF;
END //

DELIMITER ;

-- Example calls from the report. Insert matching records first.
-- CALL cursor_application_report();
-- CALL cursor_claim_report();
-- CALL sp_register_application('APP201','STU101','AY2026','Scholarship application',@msg);
-- SELECT @msg;
-- CALL sp_record_disbursement('CLM101','DISB201',1,10000.00,'TXN2026001',@msg);
-- SELECT @msg;
-- SELECT fn_total_disbursed('CLM101') AS Total_Disbursed;
-- SELECT fn_remaining_award_amount('AWD101') AS Remaining_Amount;
-- UPDATE SCHOLARSHIP_APPLICATION SET Eligibility_Status='Eligible',
--   Application_Status='Approved' WHERE Application_ID='APP101';
-- Expected rejection:
-- UPDATE SCHOLARSHIP_APPLICATION SET Application_Status='Approved',
--   Eligibility_Status='Pending' WHERE Application_ID='APP102';
-- INSERT INTO DISBURSEMENT
--   (Claim_ID,Disbursement_ID,Installment_No,Amount,Disbursement_Date,Payment_Status,Transaction_Reference)
-- VALUES('CLM101','DISB301',2,5000,CURDATE(),'Successful','TXN2026002');
-- Expected rejection:
-- INSERT INTO DISBURSEMENT
--   (Claim_ID,Disbursement_ID,Installment_No,Amount,Disbursement_Date,Payment_Status,Transaction_Reference)
-- VALUES('CLM101','DISB302',3,-100,CURDATE(),'Successful','TXN2026003');
