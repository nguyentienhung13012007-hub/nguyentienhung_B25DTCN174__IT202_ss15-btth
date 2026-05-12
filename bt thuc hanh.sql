CREATE DATABASE ss15_social_network_db;
USE ss15_social_network_db;

-- 1. TABLE USERS

CREATE TABLE users (
    user_id INT PRIMARY KEY AUTO_INCREMENT,
    username VARCHAR(50) NOT NULL UNIQUE,
    password VARCHAR(255) NOT NULL,
    email VARCHAR(100) NOT NULL UNIQUE,
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP
);


-- 2. TABLE POSTS

CREATE TABLE posts (
    post_id INT PRIMARY KEY AUTO_INCREMENT,
    user_id INT NOT NULL,
    content TEXT NOT NULL,

    like_count INT DEFAULT 0,
    comment_count INT DEFAULT 0,

    created_at DATETIME DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT fk_posts_users
    FOREIGN KEY (user_id)
    REFERENCES users(user_id)
);

-- FULLTEXT SEARCH

ALTER TABLE posts
ADD FULLTEXT(content);

-- 3. TABLE COMMENTS

CREATE TABLE comments (
    comment_id INT PRIMARY KEY AUTO_INCREMENT,
    post_id INT NOT NULL,
    user_id INT NOT NULL,
    content TEXT NOT NULL,

    created_at DATETIME DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT fk_comments_posts
    FOREIGN KEY (post_id)
    REFERENCES posts(post_id),

    CONSTRAINT fk_comments_users
    FOREIGN KEY (user_id)
    REFERENCES users(user_id)
);


-- 4. TABLE LIKES

CREATE TABLE likes (
    like_id INT PRIMARY KEY AUTO_INCREMENT,

    user_id INT NOT NULL,
    post_id INT NOT NULL,

    created_at DATETIME DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT uq_user_post
    UNIQUE(user_id, post_id),

    CONSTRAINT fk_likes_users
    FOREIGN KEY (user_id)
    REFERENCES users(user_id),

    CONSTRAINT fk_likes_posts
    FOREIGN KEY (post_id)
    REFERENCES posts(post_id)
);


-- 5. TABLE FRIENDS

CREATE TABLE friends (
    friendship_id INT PRIMARY KEY AUTO_INCREMENT,

    user_id INT NOT NULL,
    friend_id INT NOT NULL,

    status VARCHAR(20)
    CHECK(status IN ('pending', 'accepted')),

    created_at DATETIME DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT chk_not_self_friend
    CHECK(user_id <> friend_id),

    CONSTRAINT fk_friends_user
    FOREIGN KEY (user_id)
    REFERENCES users(user_id),

    CONSTRAINT fk_friends_friend
    FOREIGN KEY (friend_id)
    REFERENCES users(user_id)
);


-- 6. TABLE POST LOGS

CREATE TABLE post_logs (
    log_id INT PRIMARY KEY AUTO_INCREMENT,
    post_id INT,
    post_content TEXT,
    deleted_at DATETIME DEFAULT CURRENT_TIMESTAMP
);


INSERT INTO users(username, password, email)
VALUES
('alice', '123456', 'alice@gmail.com'),
('bob', '123456', 'bob@gmail.com'),
('charlie', '123456', 'charlie@gmail.com');


INSERT INTO posts(user_id, content)
VALUES
(1, 'Hello everyone'),
(2, 'Learning MySQL'),
(3, 'Social network project');


INSERT INTO comments(post_id, user_id, content)
VALUES
(1, 2, 'Nice post'),
(1, 3, 'Very good');


INSERT INTO likes(user_id, post_id)
VALUES
(1, 2),
(2, 1),
(3, 1);

INSERT INTO friends(user_id, friend_id, status)
VALUES
(1, 2, 'accepted'),
(1, 3, 'pending');

-- 1
create view view_user_info
as select user_id, username, email, created_at
from users ;
select * from view_user_info;

-- 2
-- tạo thủ tục có 3 tham số  p_username, p_password, p_email
-- check email -> dùng count để check nếu >0 thì đã tồn tại và ngược lại 
-- tương tự với user name 
 DELIMITER //
 create procedure sp_add_user  ( in  p_username varchar(50),
 in p_password varchar (255),
 in p_email varchar (100))
 begin 
-- check user name
declare check_username int;
declare check_email  int;

select count(*) into check_username from users where username=p_username;
if check_username >0 then 
select 'username đã tồn tại ';
else  
select count(*) into check_email from users where email=p_email;
if check_email>0 then 
signal sqlstate '45000' 
set message_text ='emaail đã tồn tại ';
else
insert into users(username,password,email
)
values (p_username,p_password,p_email);


 
end if;

end if;
 end //
 
 DELIMITER ;
 call sp_add_user('h', '123456', 'aice@gmail.com')
 
 -- 3 
 DELIMITER //
 
 create trigger tg_after_like_insert
 after insert on likes 
 for each row
 
 begin 
 UPDATE posts
 set like_count =like_count+1 
 where post_id=new.post_id;
 end //
 DELIMITER ;
 
 insert into likes(user_id,post_id)
 values (1,1);
 
  DELIMITER //
 -- giảm like 
 create trigger tg_after_like_delete
 after delete on likes 
 for each row
 
 begin 
 UPDATE posts
 set like_count =
 case 
 when like_count>0
 then
 like_count-1 
 else 0
 end 
 where post_id=old.post_id;
 end //
 DELIMITER ;
delete from likes
where user_id=1;
-- tăng cmt 
DELIMITER //

CREATE TRIGGER tg_after_comment_insert
AFTER INSERT ON comments
FOR EACH ROW
BEGIN

    UPDATE posts
    SET comment_count = comment_count + 1
    WHERE post_id = NEW.post_id;

END //

DELIMITER ;
-- giảm cmt 
DELIMITER //

CREATE TRIGGER tg_after_comment_delete
AFTER DELETE ON comments
FOR EACH ROW
BEGIN

    UPDATE posts
    SET comment_count =
        CASE
            WHEN comment_count > 0
            THEN comment_count - 1
            ELSE 0
        END
    WHERE post_id = OLD.post_id;

END //

DELIMITER ;

-- 4 
DELIMITER //

CREATE PROCEDURE sp_user_activity_report()
BEGIN

    SELECT
        u.user_id,
        u.username,

        COUNT(DISTINCT p.post_id) AS total_posts,

        COUNT(DISTINCT l.like_id) AS total_likes,

        COUNT(DISTINCT c.comment_id) AS total_comments

    FROM users u

    LEFT JOIN posts p
        ON u.user_id = p.user_id

    LEFT JOIN likes l
        ON u.user_id = l.user_id

    LEFT JOIN comments c
        ON u.user_id = c.user_id

    GROUP BY u.user_id, u.username;

END //

DELIMITER ;

 -- 5
 DELIMITER //

CREATE PROCEDURE sp_delete_user(IN p_user_id INT)
BEGIN

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
    END;

    START TRANSACTION;

    -- xóa likes
    DELETE FROM likes
    WHERE user_id = p_user_id;

    -- xóa comments
    DELETE FROM comments
    WHERE user_id = p_user_id;

    -- xóa friends
    DELETE FROM friends
    WHERE user_id = p_user_id
       OR friend_id = p_user_id;

    -- xóa posts
    DELETE FROM posts
    WHERE user_id = p_user_id;

    -- xóa user
    DELETE FROM users
    WHERE user_id = p_user_id;

    COMMIT;

END //

DELIMITER ;
-- 6 
DELIMITER //

CREATE TRIGGER before_friend_insert
BEFORE INSERT ON friends
FOR EACH ROW
BEGIN

    DECLARE check_friend INT;

    -- không tự kết bạn
    IF NEW.user_id = NEW.friend_id THEN

        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Khong the tu ket ban';

    END IF;

    -- kiểm tra trùng
    SELECT COUNT(*)
    INTO check_friend
    FROM friends
    WHERE user_id = NEW.user_id
    AND friend_id = NEW.friend_id;

    IF check_friend > 0 THEN

        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Da ton tai moi quan he ban be';

    END IF;

    -- kiểm tra quan hệ ngược
    SELECT COUNT(*)
    INTO check_friend
    FROM friends
    WHERE user_id = NEW.friend_id
    AND friend_id = NEW.user_id;

    IF check_friend > 0 THEN

        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Quan he ban be doi chieu da ton tai';

    END IF;

END //

DELIMITER ;