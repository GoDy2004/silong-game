-- MySQL dump 10.13  Distrib 9.7.1, for Win64 (x86_64)
--
-- Host: localhost    Database: silong_db
-- ------------------------------------------------------
-- Server version	9.7.1

/*!40101 SET @OLD_CHARACTER_SET_CLIENT=@@CHARACTER_SET_CLIENT */;
/*!40101 SET @OLD_CHARACTER_SET_RESULTS=@@CHARACTER_SET_RESULTS */;
/*!40101 SET @OLD_COLLATION_CONNECTION=@@COLLATION_CONNECTION */;
/*!50503 SET NAMES utf8mb4 */;
/*!40103 SET @OLD_TIME_ZONE=@@TIME_ZONE */;
/*!40103 SET TIME_ZONE='+00:00' */;
/*!40014 SET @OLD_UNIQUE_CHECKS=@@UNIQUE_CHECKS, UNIQUE_CHECKS=0 */;
/*!40014 SET @OLD_FOREIGN_KEY_CHECKS=@@FOREIGN_KEY_CHECKS, FOREIGN_KEY_CHECKS=0 */;
/*!40101 SET @OLD_SQL_MODE=@@SQL_MODE, SQL_MODE='NO_AUTO_VALUE_ON_ZERO' */;
/*!40111 SET @OLD_SQL_NOTES=@@SQL_NOTES, SQL_NOTES=0 */;

--
-- Current Database: `silong_db`
--

CREATE DATABASE /*!32312 IF NOT EXISTS*/ `silong_db` /*!40100 DEFAULT CHARACTER SET utf8mb4 COLLATE utf8mb4_0900_ai_ci */ /*!80016 DEFAULT ENCRYPTION='N' */;

USE `silong_db`;

--
-- Table structure for table `achievements`
--

DROP TABLE IF EXISTS `achievements`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `achievements` (
  `achievement_id` int NOT NULL AUTO_INCREMENT,
  `title` varchar(255) NOT NULL,
  `description` text NOT NULL,
  `category` enum('planting','collection','sponsorship','social','milestone') DEFAULT 'milestone',
  `icon` varchar(100) DEFAULT 'trophy',
  `condition_type` enum('sponsor_saplings','collect_leaves','sell_leaves','water_trees','earn_coins','watch_ads','login_days','complete_tasks','sponsor_coins') NOT NULL,
  `condition_value` int NOT NULL,
  `reward_coins` int DEFAULT '0',
  `reward_points` int DEFAULT '0',
  `is_active` tinyint(1) DEFAULT '1',
  `created_by` int DEFAULT NULL,
  `created_at` timestamp NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (`achievement_id`),
  UNIQUE KEY `uk_achievement_title` (`title`),
  KEY `created_by` (`created_by`),
  KEY `idx_category` (`category`),
  CONSTRAINT `achievements_ibfk_1` FOREIGN KEY (`created_by`) REFERENCES `users` (`id`)
) ENGINE=InnoDB AUTO_INCREMENT=34 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `achievements`
--

LOCK TABLES `achievements` WRITE;
/*!40000 ALTER TABLE `achievements` DISABLE KEYS */;
INSERT INTO `achievements` VALUES (1,'First Steps','Sponsor your very first sapling','sponsorship','sprout','sponsor_saplings',1,50,100,1,NULL,'2026-06-30 15:17:44'),(2,'Leaf Collector','Collect 1,000 leaves in the game','collection','leaf','collect_leaves',1000,30,50,1,NULL,'2026-06-30 15:17:44'),(3,'Leaf Merchant','Sell 500 leaves to NPCs','collection','coins','sell_leaves',500,30,50,1,NULL,'2026-06-30 15:17:44'),(4,'Tree Guardian','Sponsor 5 saplings','sponsorship','trees','sponsor_saplings',5,100,200,1,NULL,'2026-06-30 15:17:44'),(5,'Forest Protector','Sponsor 10 saplings','sponsorship','shield','sponsor_saplings',10,200,500,1,NULL,'2026-06-30 15:17:44'),(6,'Environmental Champion','Sponsor 50 saplings','sponsorship','star','sponsor_saplings',50,500,1000,1,NULL,'2026-06-30 15:17:44'),(7,'Dedicated Planter','Water trees 20 times','planting','droplets','water_trees',20,20,40,1,NULL,'2026-06-30 15:17:44'),(8,'Ad Supporter','Watch 5 rewarded ads','milestone','play','watch_ads',5,25,25,1,NULL,'2026-06-30 15:17:44'),(9,'Task Master','Complete 10 weekly tasks','milestone','check','complete_tasks',10,100,200,1,NULL,'2026-06-30 15:17:44'),(10,'Big Spender','Contribute 10,000 coins to sponsorships','sponsorship','coins','sponsor_coins',10000,300,500,1,NULL,'2026-06-30 15:17:44'),(11,'Forest Legend','Sponsor 100 saplings','sponsorship','trophy','sponsor_saplings',100,1000,2000,1,NULL,'2026-06-30 15:17:44');
/*!40000 ALTER TABLE `achievements` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `ad_watches`
--

DROP TABLE IF EXISTS `ad_watches`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `ad_watches` (
  `id` int NOT NULL AUTO_INCREMENT,
  `player_id` int NOT NULL,
  `watched_at` timestamp NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (`id`),
  KEY `idx_player_time` (`player_id`,`watched_at`),
  CONSTRAINT `ad_watches_ibfk_1` FOREIGN KEY (`player_id`) REFERENCES `game_players` (`player_id`) ON DELETE CASCADE
) ENGINE=InnoDB AUTO_INCREMENT=4 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `ad_watches`
--

LOCK TABLES `ad_watches` WRITE;
/*!40000 ALTER TABLE `ad_watches` DISABLE KEYS */;
/*!40000 ALTER TABLE `ad_watches` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `advertisement_limits`
--

DROP TABLE IF EXISTS `advertisement_limits`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `advertisement_limits` (
  `limit_id` int NOT NULL AUTO_INCREMENT,
  `limit_name` varchar(100) NOT NULL,
  `limit_type` enum('cooldown_seconds','hourly_max','daily_max') NOT NULL,
  `limit_value` int NOT NULL,
  `is_active` tinyint(1) DEFAULT '1',
  `updated_by` int DEFAULT NULL,
  `updated_at` timestamp NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (`limit_id`),
  KEY `updated_by` (`updated_by`),
  CONSTRAINT `advertisement_limits_ibfk_1` FOREIGN KEY (`updated_by`) REFERENCES `users` (`id`)
) ENGINE=InnoDB AUTO_INCREMENT=4 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `advertisement_limits`
--

LOCK TABLES `advertisement_limits` WRITE;
/*!40000 ALTER TABLE `advertisement_limits` DISABLE KEYS */;
INSERT INTO `advertisement_limits` VALUES (1,'Ad Cooldown','cooldown_seconds',120,1,NULL,'2026-08-09 18:56:02'),(2,'Hourly Max Ads','hourly_max',5,1,NULL,'2026-08-09 18:56:02'),(3,'Daily Max Ads','daily_max',20,1,NULL,'2026-08-09 18:56:02');
/*!40000 ALTER TABLE `advertisement_limits` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `advertisement_logs`
--

DROP TABLE IF EXISTS `advertisement_logs`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `advertisement_logs` (
  `ad_log_id` int NOT NULL AUTO_INCREMENT,
  `player_id` int NOT NULL,
  `ad_type` varchar(50) DEFAULT 'rewarded',
  `watched_at` timestamp NULL DEFAULT CURRENT_TIMESTAMP,
  `cooldown_violation` tinyint(1) DEFAULT '0',
  `rate_limit_violation` tinyint(1) DEFAULT '0',
  `ip_address` varchar(50) DEFAULT NULL,
  PRIMARY KEY (`ad_log_id`),
  KEY `idx_player_id` (`player_id`),
  KEY `idx_watched_at` (`watched_at`),
  KEY `idx_violations` (`cooldown_violation`,`rate_limit_violation`),
  CONSTRAINT `advertisement_logs_ibfk_1` FOREIGN KEY (`player_id`) REFERENCES `game_players` (`player_id`) ON DELETE CASCADE
) ENGINE=InnoDB AUTO_INCREMENT=17 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `advertisement_logs`
--

LOCK TABLES `advertisement_logs` WRITE;
/*!40000 ALTER TABLE `advertisement_logs` DISABLE KEYS */;
/*!40000 ALTER TABLE `advertisement_logs` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `announcements`
--

DROP TABLE IF EXISTS `announcements`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `announcements` (
  `announcement_id` int NOT NULL AUTO_INCREMENT,
  `title` varchar(255) NOT NULL,
  `content` text NOT NULL,
  `type` enum('event','update','maintenance','campaign','general') DEFAULT 'general',
  `status` enum('draft','published','scheduled') DEFAULT 'published',
  `scheduled_at` timestamp NULL DEFAULT NULL,
  `created_by` int DEFAULT NULL,
  `created_at` timestamp NULL DEFAULT CURRENT_TIMESTAMP,
  `updated_at` timestamp NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (`announcement_id`),
  KEY `created_by` (`created_by`),
  KEY `idx_status` (`status`),
  KEY `idx_scheduled_at` (`scheduled_at`),
  CONSTRAINT `announcements_ibfk_1` FOREIGN KEY (`created_by`) REFERENCES `users` (`id`)
) ENGINE=InnoDB AUTO_INCREMENT=3 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `announcements`
--

LOCK TABLES `announcements` WRITE;
/*!40000 ALTER TABLE `announcements` DISABLE KEYS */;
/*!40000 ALTER TABLE `announcements` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `audit_logs`
--

DROP TABLE IF EXISTS `audit_logs`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `audit_logs` (
  `log_id` int NOT NULL AUTO_INCREMENT,
  `action` varchar(255) NOT NULL,
  `user_id` int DEFAULT NULL,
  `details` json DEFAULT NULL,
  `ip_address` varchar(50) DEFAULT NULL,
  `created_at` timestamp NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (`log_id`),
  KEY `idx_user_id` (`user_id`),
  KEY `idx_action` (`action`),
  KEY `idx_created_at` (`created_at`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `audit_logs`
--

LOCK TABLES `audit_logs` WRITE;
/*!40000 ALTER TABLE `audit_logs` DISABLE KEYS */;
/*!40000 ALTER TABLE `audit_logs` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `badges`
--

DROP TABLE IF EXISTS `badges`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `badges` (
  `badge_id` int NOT NULL AUTO_INCREMENT,
  `name` varchar(255) NOT NULL,
  `description` text,
  `icon` varchar(100) DEFAULT 'award',
  `rarity` enum('common','rare','epic','legendary') DEFAULT 'common',
  `unlock_condition` text,
  `condition_type` enum('sponsor_saplings','complete_tasks','collect_leaves','achievement_count','rank_reached','manual') NOT NULL,
  `condition_value` int DEFAULT '0',
  `is_active` tinyint(1) DEFAULT '1',
  `created_by` int DEFAULT NULL,
  `created_at` timestamp NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (`badge_id`),
  UNIQUE KEY `uk_badge_name` (`name`),
  KEY `created_by` (`created_by`),
  CONSTRAINT `badges_ibfk_1` FOREIGN KEY (`created_by`) REFERENCES `users` (`id`)
) ENGINE=InnoDB AUTO_INCREMENT=22 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `badges`
--

LOCK TABLES `badges` WRITE;
/*!40000 ALTER TABLE `badges` DISABLE KEYS */;
INSERT INTO `badges` VALUES (1,'Seedling Badge','Awarded to new players','sprout','common',NULL,'rank_reached',1,1,NULL,'2026-06-30 15:17:44'),(2,'Nature Lover Badge','Sponsor at least 1 sapling','leaf','common',NULL,'sponsor_saplings',1,1,NULL,'2026-06-30 15:17:44'),(3,'Tree Guardian Badge','Sponsor at least 10 saplings','trees','rare',NULL,'sponsor_saplings',10,1,NULL,'2026-06-30 15:17:44'),(4,'Forest Protector Badge','Sponsor at least 25 saplings','shield','epic',NULL,'sponsor_saplings',25,1,NULL,'2026-06-30 15:17:44'),(5,'Environmental Hero Badge','Sponsor at least 50 saplings','trophy','legendary',NULL,'sponsor_saplings',50,1,NULL,'2026-06-30 15:17:44'),(6,'Task Warrior Badge','Complete 5 weekly tasks','check','common',NULL,'complete_tasks',5,1,NULL,'2026-06-30 15:17:44'),(7,'Achievement Hunter','Unlock 5 achievements','star','rare',NULL,'achievement_count',5,1,NULL,'2026-06-30 15:17:44');
/*!40000 ALTER TABLE `badges` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `coin_conversion_logs`
--

DROP TABLE IF EXISTS `coin_conversion_logs`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `coin_conversion_logs` (
  `log_id` int NOT NULL AUTO_INCREMENT,
  `player_id` int NOT NULL,
  `coins_used` int NOT NULL,
  `saplings_converted` int NOT NULL,
  `conversion_rate` int NOT NULL,
  `created_at` timestamp NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (`log_id`),
  KEY `idx_player_id` (`player_id`),
  KEY `idx_created_at` (`created_at`),
  CONSTRAINT `coin_conversion_logs_ibfk_1` FOREIGN KEY (`player_id`) REFERENCES `game_players` (`player_id`) ON DELETE CASCADE
) ENGINE=InnoDB AUTO_INCREMENT=5 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `coin_conversion_logs`
--

LOCK TABLES `coin_conversion_logs` WRITE;
/*!40000 ALTER TABLE `coin_conversion_logs` DISABLE KEYS */;
/*!40000 ALTER TABLE `coin_conversion_logs` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `coin_packages`
--

DROP TABLE IF EXISTS `coin_packages`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `coin_packages` (
  `package_id` int NOT NULL AUTO_INCREMENT,
  `package_name` varchar(100) NOT NULL,
  `coin_amount` int NOT NULL,
  `price` decimal(10,2) NOT NULL,
  `is_active` tinyint(1) DEFAULT '1',
  `created_at` timestamp NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (`package_id`),
  UNIQUE KEY `uk_package_name` (`package_name`)
) ENGINE=InnoDB AUTO_INCREMENT=9 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `coin_packages`
--

LOCK TABLES `coin_packages` WRITE;
/*!40000 ALTER TABLE `coin_packages` DISABLE KEYS */;
INSERT INTO `coin_packages` VALUES (1,'Starter Pack',100,10.00,1,'2026-06-25 17:55:26'),(2,'Explorer Pack',500,50.00,1,'2026-06-25 17:55:26'),(3,'Guardian Pack',1000,100.00,1,'2026-06-25 17:55:26'),(4,'Champion Pack',2000,150.00,1,'2026-06-25 17:55:26');
/*!40000 ALTER TABLE `coin_packages` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `coin_purchase_requests`
--

DROP TABLE IF EXISTS `coin_purchase_requests`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `coin_purchase_requests` (
  `purchase_id` int NOT NULL AUTO_INCREMENT,
  `player_id` int NOT NULL,
  `package_id` int NOT NULL,
  `amount_paid` decimal(10,2) NOT NULL,
  `gcash_reference_number` varchar(100) NOT NULL,
  `status` enum('pending','approved','rejected') DEFAULT 'pending',
  `admin_notes` text,
  `submitted_at` timestamp NULL DEFAULT CURRENT_TIMESTAMP,
  `verified_at` timestamp NULL DEFAULT NULL,
  `verified_by` int DEFAULT NULL,
  PRIMARY KEY (`purchase_id`),
  KEY `package_id` (`package_id`),
  KEY `verified_by` (`verified_by`),
  KEY `idx_status` (`status`),
  KEY `idx_player_id` (`player_id`),
  CONSTRAINT `coin_purchase_requests_ibfk_1` FOREIGN KEY (`player_id`) REFERENCES `game_players` (`player_id`),
  CONSTRAINT `coin_purchase_requests_ibfk_2` FOREIGN KEY (`package_id`) REFERENCES `coin_packages` (`package_id`),
  CONSTRAINT `coin_purchase_requests_ibfk_3` FOREIGN KEY (`verified_by`) REFERENCES `users` (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `coin_purchase_requests`
--

LOCK TABLES `coin_purchase_requests` WRITE;
/*!40000 ALTER TABLE `coin_purchase_requests` DISABLE KEYS */;
/*!40000 ALTER TABLE `coin_purchase_requests` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `conversion_settings`
--

DROP TABLE IF EXISTS `conversion_settings`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `conversion_settings` (
  `setting_id` int NOT NULL AUTO_INCREMENT,
  `coins_per_sapling` int NOT NULL DEFAULT '10000',
  `is_active` tinyint(1) DEFAULT '1',
  `description` varchar(255) DEFAULT NULL,
  `updated_by` int DEFAULT NULL,
  `created_at` timestamp NULL DEFAULT CURRENT_TIMESTAMP,
  `updated_at` timestamp NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (`setting_id`),
  KEY `updated_by` (`updated_by`),
  CONSTRAINT `conversion_settings_ibfk_1` FOREIGN KEY (`updated_by`) REFERENCES `users` (`id`)
) ENGINE=InnoDB AUTO_INCREMENT=2 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `conversion_settings`
--

LOCK TABLES `conversion_settings` WRITE;
/*!40000 ALTER TABLE `conversion_settings` DISABLE KEYS */;
INSERT INTO `conversion_settings` VALUES (1,10000,1,'Default: 10,000 coins = 1 real sapling',NULL,'2026-08-09 18:56:02','2026-08-09 18:56:02');
/*!40000 ALTER TABLE `conversion_settings` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `fund_allocations`
--

DROP TABLE IF EXISTS `fund_allocations`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `fund_allocations` (
  `allocation_id` int NOT NULL AUTO_INCREMENT,
  `ngo_id` int NOT NULL,
  `amount` decimal(10,2) NOT NULL,
  `description` text,
  `allocation_date` date NOT NULL,
  `created_by` int DEFAULT NULL,
  `created_at` timestamp NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (`allocation_id`),
  KEY `created_by` (`created_by`),
  KEY `idx_ngo_id` (`ngo_id`),
  CONSTRAINT `fund_allocations_ibfk_1` FOREIGN KEY (`ngo_id`) REFERENCES `ngos` (`ngo_id`),
  CONSTRAINT `fund_allocations_ibfk_2` FOREIGN KEY (`created_by`) REFERENCES `users` (`id`)
) ENGINE=InnoDB AUTO_INCREMENT=2 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `fund_allocations`
--

LOCK TABLES `fund_allocations` WRITE;
/*!40000 ALTER TABLE `fund_allocations` DISABLE KEYS */;
/*!40000 ALTER TABLE `fund_allocations` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `game_players`
--

DROP TABLE IF EXISTS `game_players`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `game_players` (
  `player_id` int NOT NULL AUTO_INCREMENT,
  `game_user_id` varchar(100) NOT NULL,
  `username` varchar(100) NOT NULL,
  `email` varchar(255) DEFAULT NULL,
  `age` int DEFAULT NULL,
  `gender` varchar(20) DEFAULT NULL,
  `password_hash` varchar(255) DEFAULT NULL,
  `created_at` timestamp NULL DEFAULT CURRENT_TIMESTAMP,
  `updated_at` timestamp NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  `last_login` datetime DEFAULT NULL,
  PRIMARY KEY (`player_id`),
  UNIQUE KEY `game_user_id` (`game_user_id`),
  KEY `idx_game_user_id` (`game_user_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `game_players`
--

LOCK TABLES `game_players` WRITE;
/*!40000 ALTER TABLE `game_players` DISABLE KEYS */;
/*!40000 ALTER TABLE `game_players` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `leaderboard_cache`
--

DROP TABLE IF EXISTS `leaderboard_cache`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `leaderboard_cache` (
  `id` int NOT NULL AUTO_INCREMENT,
  `leaderboard_type` enum('global','monthly','weekly') NOT NULL,
  `player_id` int NOT NULL,
  `rank_position` int NOT NULL,
  `saplings_sponsored` int DEFAULT '0',
  `coins_contributed` int DEFAULT '0',
  `trees_planted` int DEFAULT '0',
  `contribution_score` decimal(10,2) DEFAULT '0.00',
  `period_start` date DEFAULT NULL,
  `computed_at` timestamp NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (`id`),
  KEY `player_id` (`player_id`),
  KEY `idx_type_rank` (`leaderboard_type`,`rank_position`),
  KEY `idx_period` (`leaderboard_type`,`period_start`),
  CONSTRAINT `leaderboard_cache_ibfk_1` FOREIGN KEY (`player_id`) REFERENCES `game_players` (`player_id`) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `leaderboard_cache`
--

LOCK TABLES `leaderboard_cache` WRITE;
/*!40000 ALTER TABLE `leaderboard_cache` DISABLE KEYS */;
/*!40000 ALTER TABLE `leaderboard_cache` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `ngos`
--

DROP TABLE IF EXISTS `ngos`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `ngos` (
  `ngo_id` int NOT NULL AUTO_INCREMENT,
  `user_id` int NOT NULL,
  `ngo_name` varchar(255) NOT NULL,
  `description` text,
  `contact_email` varchar(255) DEFAULT NULL,
  `contact_phone` varchar(50) DEFAULT NULL,
  `address` text,
  `status` enum('active','inactive','pending') DEFAULT 'active',
  `created_at` timestamp NULL DEFAULT CURRENT_TIMESTAMP,
  `updated_at` timestamp NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (`ngo_id`),
  KEY `user_id` (`user_id`),
  KEY `idx_status` (`status`),
  CONSTRAINT `ngos_ibfk_1` FOREIGN KEY (`user_id`) REFERENCES `users` (`id`) ON DELETE CASCADE
) ENGINE=InnoDB AUTO_INCREMENT=4 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `ngos`
--

LOCK TABLES `ngos` WRITE;
/*!40000 ALTER TABLE `ngos` DISABLE KEYS */;
INSERT INTO `ngos` VALUES (1,3,'Gody','SK Youth of Labogon','godwello91@gmail.com','09123123123','Labogon Mandaue City','inactive','2026-06-27 16:35:34','2026-06-27 16:40:02'),(2,4,'MEGAN','SK YOUTH OF LABOGON','megancabahug2@gmail.com','09456456','Labogon M.C','active','2026-06-27 16:41:08','2026-06-27 16:41:08'),(3,5,'Prencis','I am student','prencisjanetemplo1@gmail.com','09123123','Labogon M.C','active','2026-06-29 13:10:40','2026-06-29 13:10:40');
/*!40000 ALTER TABLE `ngos` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `notifications`
--

DROP TABLE IF EXISTS `notifications`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `notifications` (
  `notification_id` int NOT NULL AUTO_INCREMENT,
  `player_id` int NOT NULL,
  `type` enum('coin_approved','coin_rejected','sponsorship_completed','achievement_unlocked','badge_earned','weekly_task_completed','sapling_planted','report_approved','ngo_project_completed','announcement','rank_up','reward_claimed') NOT NULL,
  `title` varchar(255) NOT NULL,
  `message` text NOT NULL,
  `is_read` tinyint(1) DEFAULT '0',
  `reference_id` int DEFAULT NULL,
  `reference_type` varchar(50) DEFAULT NULL,
  `created_at` timestamp NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (`notification_id`),
  KEY `idx_player_id` (`player_id`),
  KEY `idx_is_read` (`is_read`),
  KEY `idx_created_at` (`created_at`),
  CONSTRAINT `notifications_ibfk_1` FOREIGN KEY (`player_id`) REFERENCES `game_players` (`player_id`) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `notifications`
--

LOCK TABLES `notifications` WRITE;
/*!40000 ALTER TABLE `notifications` DISABLE KEYS */;
/*!40000 ALTER TABLE `notifications` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `planting_reports`
--

DROP TABLE IF EXISTS `planting_reports`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `planting_reports` (
  `report_id` int NOT NULL AUTO_INCREMENT,
  `ngo_id` int NOT NULL,
  `project_name` varchar(255) NOT NULL,
  `tree_species` varchar(255) NOT NULL,
  `tree_count` int NOT NULL,
  `planting_date` date NOT NULL,
  `province` varchar(100) NOT NULL,
  `municipality` varchar(100) NOT NULL,
  `barangay` varchar(100) NOT NULL,
  `notes` text,
  `status` enum('pending','approved','rejected') DEFAULT 'pending',
  `admin_remarks` text,
  `approved_at` timestamp NULL DEFAULT NULL,
  `reviewed_by` int DEFAULT NULL,
  `created_at` timestamp NULL DEFAULT CURRENT_TIMESTAMP,
  `updated_at` timestamp NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (`report_id`),
  KEY `reviewed_by` (`reviewed_by`),
  KEY `idx_ngo_id` (`ngo_id`),
  KEY `idx_status` (`status`),
  CONSTRAINT `planting_reports_ibfk_1` FOREIGN KEY (`ngo_id`) REFERENCES `ngos` (`ngo_id`),
  CONSTRAINT `planting_reports_ibfk_2` FOREIGN KEY (`reviewed_by`) REFERENCES `users` (`id`)
) ENGINE=InnoDB AUTO_INCREMENT=5 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `planting_reports`
--

LOCK TABLES `planting_reports` WRITE;
/*!40000 ALTER TABLE `planting_reports` DISABLE KEYS */;
INSERT INTO `planting_reports` VALUES (3,3,'REFORESTATION','Talisay',1,'2026-02-01','Cebu','Mandaue','Labogon','Successfully planted on Brgy Labogon','approved','','2026-07-01 06:19:00',1,'2026-07-01 06:13:31','2026-07-01 06:18:59'),(4,3,'Reforestation in Brgy Labogon','Narra',1,'2026-02-21','Cebu','Mandaue','Labogom','Succes','approved','Goods','2026-08-21 19:13:16',1,'2026-08-21 19:12:46','2026-08-21 19:13:15');
/*!40000 ALTER TABLE `planting_reports` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `player_achievements`
--

DROP TABLE IF EXISTS `player_achievements`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `player_achievements` (
  `id` int NOT NULL AUTO_INCREMENT,
  `player_id` int NOT NULL,
  `achievement_id` int NOT NULL,
  `unlocked_at` timestamp NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (`id`),
  UNIQUE KEY `unique_player_achievement` (`player_id`,`achievement_id`),
  KEY `achievement_id` (`achievement_id`),
  KEY `idx_player_id` (`player_id`),
  CONSTRAINT `player_achievements_ibfk_1` FOREIGN KEY (`player_id`) REFERENCES `game_players` (`player_id`) ON DELETE CASCADE,
  CONSTRAINT `player_achievements_ibfk_2` FOREIGN KEY (`achievement_id`) REFERENCES `achievements` (`achievement_id`)
) ENGINE=InnoDB AUTO_INCREMENT=28 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `player_achievements`
--

LOCK TABLES `player_achievements` WRITE;
/*!40000 ALTER TABLE `player_achievements` DISABLE KEYS */;
/*!40000 ALTER TABLE `player_achievements` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `player_badges`
--

DROP TABLE IF EXISTS `player_badges`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `player_badges` (
  `id` int NOT NULL AUTO_INCREMENT,
  `player_id` int NOT NULL,
  `badge_id` int NOT NULL,
  `earned_at` timestamp NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (`id`),
  UNIQUE KEY `unique_player_badge` (`player_id`,`badge_id`),
  KEY `badge_id` (`badge_id`),
  KEY `idx_player_id` (`player_id`),
  CONSTRAINT `player_badges_ibfk_1` FOREIGN KEY (`player_id`) REFERENCES `game_players` (`player_id`) ON DELETE CASCADE,
  CONSTRAINT `player_badges_ibfk_2` FOREIGN KEY (`badge_id`) REFERENCES `badges` (`badge_id`)
) ENGINE=InnoDB AUTO_INCREMENT=13 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `player_badges`
--

LOCK TABLES `player_badges` WRITE;
/*!40000 ALTER TABLE `player_badges` DISABLE KEYS */;
/*!40000 ALTER TABLE `player_badges` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `player_game_progress`
--

DROP TABLE IF EXISTS `player_game_progress`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `player_game_progress` (
  `player_id` int NOT NULL,
  `leaf_count` int DEFAULT '0',
  `leaves_by_type` json DEFAULT NULL,
  `seed_count` int NOT NULL DEFAULT '5',
  `seeds_owned` json DEFAULT NULL,
  `selected_seed` varchar(50) NOT NULL DEFAULT 'starter_seed',
  `tutorial_step` int NOT NULL DEFAULT '0',
  `pos_x` float DEFAULT '0',
  `pos_y` float DEFAULT '0',
  `planted_trees` json DEFAULT NULL,
  `total_leaves_collected` int DEFAULT '0',
  `total_leaves_sold` int DEFAULT '0',
  `total_trees_watered` int DEFAULT '0',
  `total_coins_earned` int DEFAULT '0',
  `last_saved` timestamp NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  `last_action_at` timestamp NULL DEFAULT NULL,
  PRIMARY KEY (`player_id`),
  CONSTRAINT `player_game_progress_ibfk_1` FOREIGN KEY (`player_id`) REFERENCES `game_players` (`player_id`) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `player_game_progress`
--

LOCK TABLES `player_game_progress` WRITE;
/*!40000 ALTER TABLE `player_game_progress` DISABLE KEYS */;
/*!40000 ALTER TABLE `player_game_progress` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `player_ranks`
--

DROP TABLE IF EXISTS `player_ranks`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `player_ranks` (
  `id` int NOT NULL AUTO_INCREMENT,
  `player_id` int NOT NULL,
  `rank_id` int NOT NULL,
  `total_points` int DEFAULT '0',
  `total_saplings_sponsored` int DEFAULT '0',
  `total_coins_contributed` int DEFAULT '0',
  `trees_verified_planted` int DEFAULT '0',
  `updated_at` timestamp NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (`id`),
  UNIQUE KEY `player_id` (`player_id`),
  KEY `rank_id` (`rank_id`),
  KEY `idx_total_points` (`total_points` DESC),
  KEY `idx_total_saplings` (`total_saplings_sponsored` DESC),
  CONSTRAINT `player_ranks_ibfk_1` FOREIGN KEY (`player_id`) REFERENCES `game_players` (`player_id`) ON DELETE CASCADE,
  CONSTRAINT `player_ranks_ibfk_2` FOREIGN KEY (`rank_id`) REFERENCES `rank_definitions` (`rank_id`)
) ENGINE=InnoDB AUTO_INCREMENT=2697 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `player_ranks`
--

LOCK TABLES `player_ranks` WRITE;
/*!40000 ALTER TABLE `player_ranks` DISABLE KEYS */;
/*!40000 ALTER TABLE `player_ranks` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `player_statistics`
--

DROP TABLE IF EXISTS `player_statistics`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `player_statistics` (
  `stat_id` int NOT NULL AUTO_INCREMENT,
  `player_id` int NOT NULL,
  `total_leaves_collected` bigint DEFAULT '0',
  `total_leaves_sold` bigint DEFAULT '0',
  `total_trees_watered` int DEFAULT '0',
  `total_ads_watched` int DEFAULT '0',
  `total_coins_earned` bigint DEFAULT '0',
  `total_coins_spent` bigint DEFAULT '0',
  `total_coins_converted` bigint DEFAULT '0',
  `total_saplings_sponsored` int DEFAULT '0',
  `total_trees_planted` int DEFAULT '0',
  `login_streak` int DEFAULT '0',
  `last_login` date DEFAULT NULL,
  `updated_at` timestamp NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (`stat_id`),
  UNIQUE KEY `player_id` (`player_id`),
  CONSTRAINT `player_statistics_ibfk_1` FOREIGN KEY (`player_id`) REFERENCES `game_players` (`player_id`) ON DELETE CASCADE
) ENGINE=InnoDB AUTO_INCREMENT=21 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `player_statistics`
--

LOCK TABLES `player_statistics` WRITE;
/*!40000 ALTER TABLE `player_statistics` DISABLE KEYS */;
/*!40000 ALTER TABLE `player_statistics` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `player_wallets`
--

DROP TABLE IF EXISTS `player_wallets`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `player_wallets` (
  `wallet_id` int NOT NULL AUTO_INCREMENT,
  `player_id` int NOT NULL,
  `coin_balance` int DEFAULT '0',
  `updated_at` timestamp NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (`wallet_id`),
  UNIQUE KEY `player_id` (`player_id`),
  CONSTRAINT `player_wallets_ibfk_1` FOREIGN KEY (`player_id`) REFERENCES `game_players` (`player_id`) ON DELETE CASCADE
) ENGINE=InnoDB AUTO_INCREMENT=271 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `player_wallets`
--

LOCK TABLES `player_wallets` WRITE;
/*!40000 ALTER TABLE `player_wallets` DISABLE KEYS */;
/*!40000 ALTER TABLE `player_wallets` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `player_weekly_tasks`
--

DROP TABLE IF EXISTS `player_weekly_tasks`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `player_weekly_tasks` (
  `id` int NOT NULL AUTO_INCREMENT,
  `player_id` int NOT NULL,
  `task_id` int NOT NULL,
  `week_start` date NOT NULL,
  `progress` int DEFAULT '0',
  `is_completed` tinyint(1) DEFAULT '0',
  `is_reward_claimed` tinyint(1) DEFAULT '0',
  `completed_at` timestamp NULL DEFAULT NULL,
  `claimed_at` timestamp NULL DEFAULT NULL,
  PRIMARY KEY (`id`),
  UNIQUE KEY `unique_player_task_week` (`player_id`,`task_id`,`week_start`),
  KEY `task_id` (`task_id`),
  KEY `idx_player_week` (`player_id`,`week_start`),
  CONSTRAINT `player_weekly_tasks_ibfk_1` FOREIGN KEY (`player_id`) REFERENCES `game_players` (`player_id`) ON DELETE CASCADE,
  CONSTRAINT `player_weekly_tasks_ibfk_2` FOREIGN KEY (`task_id`) REFERENCES `weekly_tasks` (`task_id`)
) ENGINE=InnoDB AUTO_INCREMENT=801 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `player_weekly_tasks`
--

LOCK TABLES `player_weekly_tasks` WRITE;
/*!40000 ALTER TABLE `player_weekly_tasks` DISABLE KEYS */;
/*!40000 ALTER TABLE `player_weekly_tasks` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `rank_definitions`
--

DROP TABLE IF EXISTS `rank_definitions`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `rank_definitions` (
  `rank_id` int NOT NULL AUTO_INCREMENT,
  `rank_name` varchar(100) NOT NULL,
  `rank_level` int NOT NULL,
  `min_saplings` int DEFAULT '0',
  `min_points` int DEFAULT '0',
  `icon` varchar(100) DEFAULT 'leaf',
  `color` varchar(20) DEFAULT '#16a34a',
  `description` text,
  `created_at` timestamp NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (`rank_id`),
  UNIQUE KEY `rank_level` (`rank_level`),
  UNIQUE KEY `uk_rank_name` (`rank_name`)
) ENGINE=InnoDB AUTO_INCREMENT=16 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `rank_definitions`
--

LOCK TABLES `rank_definitions` WRITE;
/*!40000 ALTER TABLE `rank_definitions` DISABLE KEYS */;
INSERT INTO `rank_definitions` VALUES (1,'Seedling',1,0,0,'sprout','#86efac','Just starting your journey','2026-06-30 15:17:44'),(2,'Tree Supporter',2,1,100,'leaf','#4ade80','You sponsored your first sapling!','2026-06-30 15:17:44'),(3,'Tree Guardian',3,5,500,'trees','#22c55e','A dedicated tree guardian','2026-06-30 15:17:44'),(4,'Forest Protector',4,15,1500,'shield','#16a34a','Protecting forests one tree at a time','2026-06-30 15:17:44'),(5,'Environmental Advocate',5,30,3000,'heart','#15803d','A true advocate for the environment','2026-06-30 15:17:44'),(6,'Environmental Champion',6,50,6000,'star','#166534','Champion of the environment','2026-06-30 15:17:44'),(7,'Forest Hero',7,100,12000,'trophy','#052e16','A legendary Forest Hero','2026-06-30 15:17:44');
/*!40000 ALTER TABLE `rank_definitions` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `report_images`
--

DROP TABLE IF EXISTS `report_images`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `report_images` (
  `image_id` int NOT NULL AUTO_INCREMENT,
  `report_id` int NOT NULL,
  `image_url` varchar(500) NOT NULL,
  `uploaded_at` timestamp NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (`image_id`),
  KEY `idx_report_id` (`report_id`),
  CONSTRAINT `report_images_ibfk_1` FOREIGN KEY (`report_id`) REFERENCES `planting_reports` (`report_id`) ON DELETE CASCADE
) ENGINE=InnoDB AUTO_INCREMENT=5 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `report_images`
--

LOCK TABLES `report_images` WRITE;
/*!40000 ALTER TABLE `report_images` DISABLE KEYS */;
INSERT INTO `report_images` VALUES (3,3,'/uploads/reports/report-1782886411253-312873229.jpg','2026-07-01 06:13:31'),(4,4,'/uploads/reports/report-1787339566483-685222487.png','2026-08-21 19:12:46');
/*!40000 ALTER TABLE `report_images` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `revenue_records`
--

DROP TABLE IF EXISTS `revenue_records`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `revenue_records` (
  `revenue_id` int NOT NULL AUTO_INCREMENT,
  `source` enum('advertisement','coin_purchase','sponsorship') NOT NULL,
  `amount` decimal(10,2) NOT NULL,
  `description` varchar(255) DEFAULT NULL,
  `reference_id` int DEFAULT NULL,
  `created_at` timestamp NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (`revenue_id`),
  KEY `idx_source` (`source`),
  KEY `idx_created_at` (`created_at`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `revenue_records`
--

LOCK TABLES `revenue_records` WRITE;
/*!40000 ALTER TABLE `revenue_records` DISABLE KEYS */;
/*!40000 ALTER TABLE `revenue_records` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `seed_types`
--

DROP TABLE IF EXISTS `seed_types`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `seed_types` (
  `seed_type_key` varchar(50) NOT NULL,
  `name` varchar(100) NOT NULL,
  `cost_coins` int NOT NULL DEFAULT '0',
  `pack_size` int NOT NULL DEFAULT '1',
  `leaf_value` int NOT NULL DEFAULT '5',
  `tier` int NOT NULL DEFAULT '1',
  `is_active` tinyint(1) NOT NULL DEFAULT '1',
  PRIMARY KEY (`seed_type_key`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `seed_types`
--

LOCK TABLES `seed_types` WRITE;
/*!40000 ALTER TABLE `seed_types` DISABLE KEYS */;
INSERT INTO `seed_types` VALUES ('apple_seed','Apple Seed',1200,5,15,4,1),('narra_seed','Narra Seed',500,5,5,2,1),('starter_seed','Starter Seed',0,1,5,1,0),('tropical_almond_seed','Tropical Almond Seed',1000,5,10,3,1);
/*!40000 ALTER TABLE `seed_types` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `sponsorships`
--

DROP TABLE IF EXISTS `sponsorships`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `sponsorships` (
  `sponsorship_id` int NOT NULL AUTO_INCREMENT,
  `player_id` int NOT NULL,
  `tree_quantity` int NOT NULL,
  `coins_spent` int NOT NULL,
  `status` enum('pending','allocated','planted') DEFAULT 'pending',
  `ngo_id` int DEFAULT NULL,
  `created_at` timestamp NULL DEFAULT CURRENT_TIMESTAMP,
  `updated_at` timestamp NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (`sponsorship_id`),
  KEY `ngo_id` (`ngo_id`),
  KEY `idx_player_id` (`player_id`),
  KEY `idx_status` (`status`),
  CONSTRAINT `sponsorships_ibfk_1` FOREIGN KEY (`player_id`) REFERENCES `game_players` (`player_id`),
  CONSTRAINT `sponsorships_ibfk_2` FOREIGN KEY (`ngo_id`) REFERENCES `ngos` (`ngo_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `sponsorships`
--

LOCK TABLES `sponsorships` WRITE;
/*!40000 ALTER TABLE `sponsorships` DISABLE KEYS */;
/*!40000 ALTER TABLE `sponsorships` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `users`
--

DROP TABLE IF EXISTS `users`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `users` (
  `id` int NOT NULL AUTO_INCREMENT,
  `username` varchar(100) NOT NULL,
  `email` varchar(255) NOT NULL,
  `password` varchar(255) NOT NULL,
  `role` enum('ADMIN','NGO') NOT NULL,
  `created_at` timestamp NULL DEFAULT CURRENT_TIMESTAMP,
  `updated_at` timestamp NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (`id`),
  UNIQUE KEY `username` (`username`),
  UNIQUE KEY `email` (`email`),
  KEY `idx_email` (`email`),
  KEY `idx_role` (`role`)
) ENGINE=InnoDB AUTO_INCREMENT=6 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `users`
--

LOCK TABLES `users` WRITE;
/*!40000 ALTER TABLE `users` DISABLE KEYS */;
INSERT INTO `users` VALUES (1,'admin','admin@silong.ph','$2a$10$GjBWig1pDNPPd27S.jiPReVOnDKfpxa8raI6rN5TFCn9EIUkHlcbO','ADMIN','2026-06-25 17:55:26','2026-06-27 16:32:52'),(3,'admin@silong.ph','godwello91@gmail.com','$2a$10$MFeBq5DQYehNUoz7CmOBpuHbm369OPL3q8MD9VmkTx8QglXdvQZk2','NGO','2026-06-27 16:35:34','2026-06-27 16:35:34'),(4,'cabahug','megancabahug2@gmail.com','$2a$10$6ycYILav7NBM6om1KoslTeRKomDPvPVxAVVb.dVGj.mMvl8JlJ6hO','NGO','2026-06-27 16:41:08','2026-06-27 16:41:08'),(5,'Prencis','prencisjanetemplo1@gmail.com','$2a$10$l0QWfpJOSSv2H//lWgW1ieejsz.T6XW3Sbvau77xQuwrO3vVyDhw2','NGO','2026-06-29 13:10:40','2026-06-29 13:10:40');
/*!40000 ALTER TABLE `users` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `wallet_transactions`
--

DROP TABLE IF EXISTS `wallet_transactions`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `wallet_transactions` (
  `transaction_id` int NOT NULL AUTO_INCREMENT,
  `player_id` int NOT NULL,
  `transaction_type` enum('credit','debit') NOT NULL,
  `amount` int NOT NULL,
  `description` varchar(255) DEFAULT NULL,
  `reference_id` int DEFAULT NULL,
  `created_at` timestamp NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (`transaction_id`),
  KEY `idx_player_id` (`player_id`),
  KEY `idx_created_at` (`created_at`),
  CONSTRAINT `wallet_transactions_ibfk_1` FOREIGN KEY (`player_id`) REFERENCES `game_players` (`player_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `wallet_transactions`
--

LOCK TABLES `wallet_transactions` WRITE;
/*!40000 ALTER TABLE `wallet_transactions` DISABLE KEYS */;
/*!40000 ALTER TABLE `wallet_transactions` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `weekly_tasks`
--

DROP TABLE IF EXISTS `weekly_tasks`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `weekly_tasks` (
  `task_id` int NOT NULL AUTO_INCREMENT,
  `title` varchar(255) NOT NULL,
  `description` text,
  `task_type` enum('collect_leaves','sell_leaves','water_trees','watch_ads','sponsor_sapling','plant_trees','earn_coins') NOT NULL,
  `target_amount` int NOT NULL,
  `reward_coins` int DEFAULT '0',
  `reward_points` int DEFAULT '0',
  `reward_badge_id` int DEFAULT NULL,
  `is_active` tinyint(1) DEFAULT '1',
  `created_by` int DEFAULT NULL,
  `created_at` timestamp NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (`task_id`),
  UNIQUE KEY `uk_weekly_task_title` (`title`),
  KEY `created_by` (`created_by`),
  KEY `idx_is_active` (`is_active`),
  CONSTRAINT `weekly_tasks_ibfk_1` FOREIGN KEY (`created_by`) REFERENCES `users` (`id`)
) ENGINE=InnoDB AUTO_INCREMENT=19 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `weekly_tasks`
--

LOCK TABLES `weekly_tasks` WRITE;
/*!40000 ALTER TABLE `weekly_tasks` DISABLE KEYS */;
INSERT INTO `weekly_tasks` VALUES (1,'Leaf Collector','Collect 100 leaves in the game','collect_leaves',100,20,30,NULL,1,NULL,'2026-06-30 15:17:44'),(2,'Leaf Merchant','Sell 500 leaves to NPCs','sell_leaves',500,30,50,NULL,1,NULL,'2026-06-30 15:17:44'),(3,'Tree Caretaker','Water 20 trees','water_trees',20,25,40,NULL,1,NULL,'2026-06-30 15:17:44'),(4,'Ad Supporter','Watch 5 rewarded ads','watch_ads',5,15,20,NULL,1,NULL,'2026-06-30 15:17:44'),(5,'Sapling Sponsor','Sponsor 1 sapling this week','sponsor_sapling',1,50,100,NULL,1,NULL,'2026-06-30 15:17:44'),(6,'Super Sponsor','Sponsor 5 saplings this week','sponsor_sapling',5,200,400,NULL,1,NULL,'2026-06-30 15:17:44');
/*!40000 ALTER TABLE `weekly_tasks` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Dumping events for database 'silong_db'
--

--
-- Dumping routines for database 'silong_db'
--
/*!50003 DROP PROCEDURE IF EXISTS `silong_add_column_if_missing` */;
/*!50003 SET @saved_cs_client      = @@character_set_client */ ;
/*!50003 SET @saved_cs_results     = @@character_set_results */ ;
/*!50003 SET @saved_col_connection = @@collation_connection */ ;
/*!50003 SET character_set_client  = utf8mb4 */ ;
/*!50003 SET character_set_results = utf8mb4 */ ;
/*!50003 SET collation_connection  = utf8mb4_0900_ai_ci */ ;
/*!50003 SET @saved_sql_mode       = @@sql_mode */ ;
/*!50003 SET sql_mode              = 'ONLY_FULL_GROUP_BY,STRICT_TRANS_TABLES,NO_ZERO_IN_DATE,NO_ZERO_DATE,ERROR_FOR_DIVISION_BY_ZERO,NO_ENGINE_SUBSTITUTION' */ ;
DELIMITER ;;
CREATE DEFINER=`root`@`localhost` PROCEDURE `silong_add_column_if_missing`(
  IN tbl VARCHAR(64), IN col VARCHAR(64), IN col_def VARCHAR(255)
)
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.COLUMNS
    WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = tbl AND COLUMN_NAME = col
  ) THEN
    SET @ddl = CONCAT('ALTER TABLE ', tbl, ' ADD COLUMN ', col, ' ', col_def);
    PREPARE stmt FROM @ddl;
    EXECUTE stmt;
    DEALLOCATE PREPARE stmt;
  END IF;
END ;;
DELIMITER ;
/*!50003 SET sql_mode              = @saved_sql_mode */ ;
/*!50003 SET character_set_client  = @saved_cs_client */ ;
/*!50003 SET character_set_results = @saved_cs_results */ ;
/*!50003 SET collation_connection  = @saved_col_connection */ ;
/*!50003 DROP PROCEDURE IF EXISTS `silong_add_unique` */;
/*!50003 SET @saved_cs_client      = @@character_set_client */ ;
/*!50003 SET @saved_cs_results     = @@character_set_results */ ;
/*!50003 SET @saved_col_connection = @@collation_connection */ ;
/*!50003 SET character_set_client  = utf8mb4 */ ;
/*!50003 SET character_set_results = utf8mb4 */ ;
/*!50003 SET collation_connection  = utf8mb4_0900_ai_ci */ ;
/*!50003 SET @saved_sql_mode       = @@sql_mode */ ;
/*!50003 SET sql_mode              = 'ONLY_FULL_GROUP_BY,STRICT_TRANS_TABLES,NO_ZERO_IN_DATE,NO_ZERO_DATE,ERROR_FOR_DIVISION_BY_ZERO,NO_ENGINE_SUBSTITUTION' */ ;
DELIMITER ;;
CREATE DEFINER=`root`@`localhost` PROCEDURE `silong_add_unique`(IN tbl VARCHAR(64), IN idx VARCHAR(64), IN cols VARCHAR(255))
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.STATISTICS
    WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = tbl AND INDEX_NAME = idx
  ) THEN
    SET @ddl = CONCAT('ALTER TABLE ', tbl, ' ADD UNIQUE KEY ', idx, ' (', cols, ')');
    PREPARE st FROM @ddl; EXECUTE st; DEALLOCATE PREPARE st;
  END IF;
END ;;
DELIMITER ;
/*!50003 SET sql_mode              = @saved_sql_mode */ ;
/*!50003 SET character_set_client  = @saved_cs_client */ ;
/*!50003 SET character_set_results = @saved_cs_results */ ;
/*!50003 SET collation_connection  = @saved_col_connection */ ;
/*!40103 SET TIME_ZONE=@OLD_TIME_ZONE */;

/*!40101 SET SQL_MODE=@OLD_SQL_MODE */;
/*!40014 SET FOREIGN_KEY_CHECKS=@OLD_FOREIGN_KEY_CHECKS */;
/*!40014 SET UNIQUE_CHECKS=@OLD_UNIQUE_CHECKS */;
/*!40101 SET CHARACTER_SET_CLIENT=@OLD_CHARACTER_SET_CLIENT */;
/*!40101 SET CHARACTER_SET_RESULTS=@OLD_CHARACTER_SET_RESULTS */;
/*!40101 SET COLLATION_CONNECTION=@OLD_COLLATION_CONNECTION */;
/*!40111 SET SQL_NOTES=@OLD_SQL_NOTES */;

-- Dump completed on 2026-09-17  0:50:24
