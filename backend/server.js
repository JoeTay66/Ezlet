// server.js - Fixed middleware order for Stripe webhooks
const express = require('express');
const mysql = require('mysql2/promise');
const bcrypt = require('bcrypt');
const cors = require('cors');
const nodemailer = require('nodemailer');
const crypto = require('crypto');
const path = require('path');
require('dotenv').config();

const app = express();
const PORT = process.env.PORT || 5001;

const cron = require('node-cron');
const axios = require('axios');

// IMPORTANT: Webhook middleware MUST come BEFORE express.json()
app.use('/api/stripe/webhook', express.raw({ type: 'application/json' }));

// Other middleware
app.use(cors());
app.use(express.json());
app.use(express.static('public'));

// Database connection configuration
const dbConfig = {
  host: process.env.DB_HOST || '127.0.0.1',
  user: process.env.DB_USER || 'root',
  password: process.env.DB_PASSWORD || 'joetay0810.',
  database: process.env.DB_NAME || 'ezlet_db',
  waitForConnections: true,
  connectionLimit: 10,
  queueLimit: 0
};

const pool = mysql.createPool(dbConfig);

// Email configuration
const emailTransporter = nodemailer.createTransport({
  service: 'gmail',
  auth: {
    user: process.env.EMAIL_USER || 'ececwallet@gmail.com',
    pass: process.env.EMAIL_PASSWORD || 'fhfm dhof svlm hzfk'
  }
});

async function initializeDatabase() {
  try {
    // Create database if not exists
    const connectionConfig = {
      host: process.env.DB_HOST || '127.0.0.1',
      user: process.env.DB_USER || 'root',
      password: process.env.DB_PASSWORD || 'joetay0810.'
    };

    const tempConnection = await mysql.createConnection(connectionConfig);
    await tempConnection.execute(`CREATE DATABASE IF NOT EXISTS ${process.env.DB_NAME || 'ezlet_db'}`);
    await tempConnection.end();
    console.log(`✅ Database '${process.env.DB_NAME || 'ezlet_db'}' ensured to exist!`);

    const connection = await pool.getConnection();

    // ── users ────────────────────────────────────────────────────────────────
    console.log('Creating users table...');
    await connection.execute(`
      CREATE TABLE IF NOT EXISTS users (
        id INT AUTO_INCREMENT PRIMARY KEY,
        username VARCHAR(80) UNIQUE NOT NULL,
        email VARCHAR(120) UNIQUE NOT NULL,
        phone_number VARCHAR(20) NOT NULL,
        country VARCHAR(100) NOT NULL,
        password_hash VARCHAR(255) NOT NULL,
        pin_hash VARCHAR(255),
        created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
        updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
        is_active BOOLEAN DEFAULT TRUE,
        INDEX idx_username (username),
        INDEX idx_email (email),
        INDEX idx_phone (phone_number),
        INDEX idx_country (country)
      )
    `);
    console.log('✅ Users table created/verified!');

    // ── email_verification_tokens ────────────────────────────────────────────
    console.log('Creating email verification tokens table...');
    await connection.execute(`
      CREATE TABLE IF NOT EXISTS email_verification_tokens (
        id INT AUTO_INCREMENT PRIMARY KEY,
        email VARCHAR(120) NOT NULL,
        token VARCHAR(100) UNIQUE NOT NULL,
        created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
        expires_at TIMESTAMP NOT NULL,
        is_used BOOLEAN DEFAULT FALSE,
        user_data TEXT,
        INDEX idx_email (email),
        INDEX idx_token (token),
        INDEX idx_expires_at (expires_at)
      )
    `);
    console.log('✅ Email verification tokens table created/verified!');

    // ── password_reset_tokens ────────────────────────────────────────────────
    console.log('Creating password reset tokens table...');
    await connection.execute(`
      CREATE TABLE IF NOT EXISTS password_reset_tokens (
        id INT AUTO_INCREMENT PRIMARY KEY,
        user_id INT NOT NULL,
        email VARCHAR(120) NOT NULL,
        token VARCHAR(100) UNIQUE NOT NULL,
        created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
        expires_at TIMESTAMP NOT NULL,
        is_used BOOLEAN DEFAULT FALSE,
        FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE,
        INDEX idx_token (token),
        INDEX idx_email (email),
        INDEX idx_user_id (user_id),
        INDEX idx_expires_at (expires_at)
      )
    `);
    console.log('✅ Password reset tokens table created/verified!');

    // ── user_currency_accounts ───────────────────────────────────────────────
    console.log('Creating user currency accounts table...');
    await connection.execute(`
      CREATE TABLE IF NOT EXISTS user_currency_accounts (
        id INT AUTO_INCREMENT PRIMARY KEY,
        user_id INT NOT NULL,
        currency_code VARCHAR(3) NOT NULL,
        balance DECIMAL(15,2) DEFAULT 0.00,
        is_default BOOLEAN DEFAULT FALSE,
        is_active BOOLEAN DEFAULT TRUE,
        payment_method_id VARCHAR(255) NULL,
        payment_processor VARCHAR(50) DEFAULT 'manual',
        created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
        updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
        FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE,
        UNIQUE KEY unique_user_currency (user_id, currency_code),
        INDEX idx_user_id (user_id),
        INDEX idx_currency_code (currency_code),
        INDEX idx_is_default (is_default),
        INDEX idx_is_active (is_active),
        INDEX idx_payment_method_id (payment_method_id),
        INDEX idx_payment_processor (payment_processor)
      )
    `);
    console.log('✅ User currency accounts table created/verified!');

    // 在 server.js 的 initializeDatabase 函数里添加
    console.log('Creating daily currency rates table...');
    await connection.execute(`
  CREATE TABLE IF NOT EXISTS daily_currency_rates (
    id INT AUTO_INCREMENT PRIMARY KEY,
    from_currency VARCHAR(3) NOT NULL,
    to_currency VARCHAR(3) NOT NULL,
    rate DECIMAL(15,6) NOT NULL,
    recorded_date DATE NOT NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    UNIQUE KEY unique_rate_day (from_currency, to_currency, recorded_date)
  )
`);
    // ── user_transactions ────────────────────────────────────────────────────
    console.log('Creating user transactions table...');
    await connection.execute(`
      CREATE TABLE IF NOT EXISTS user_transactions (
        id INT AUTO_INCREMENT PRIMARY KEY,
        user_id INT NOT NULL,
        currency_code VARCHAR(3) NOT NULL,
        transaction_type ENUM('deposit', 'withdrawal', 'transfer_in', 'transfer_out', 'conversion', 'fee', 'payment') NOT NULL,
        amount DECIMAL(15,2) NOT NULL,
        fee_amount DECIMAL(15,2) DEFAULT 0.00,
        balance_before DECIMAL(15,2) NOT NULL,
        balance_after DECIMAL(15,2) NOT NULL,
        description TEXT,
        reference_id VARCHAR(100),
        stripe_payment_intent_id VARCHAR(255) NULL,
        payment_processor VARCHAR(50) DEFAULT 'manual',
        created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
        FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE,
        INDEX idx_user_id (user_id),
        INDEX idx_currency_code (currency_code),
        INDEX idx_transaction_type (transaction_type),
        INDEX idx_created_at (created_at),
        INDEX idx_reference_id (reference_id),
        INDEX idx_stripe_payment_intent_id (stripe_payment_intent_id),
        INDEX idx_payment_processor (payment_processor)
      )
    `);
    console.log('✅ User transactions table created/verified!');

    // ── user_transfers ───────────────────────────────────────────────────────
    console.log('Creating user transfer history table...');
    await connection.execute(`
      CREATE TABLE IF NOT EXISTS user_transfers (
        id INT AUTO_INCREMENT PRIMARY KEY,
        from_user_id INT NOT NULL,
        to_user_id INT NOT NULL,
        currency_code VARCHAR(3) NOT NULL,
        amount DECIMAL(15,2) NOT NULL,
        exchange_rate DECIMAL(10,6) DEFAULT 1.000000,
        converted_amount DECIMAL(15,2),
        converted_currency VARCHAR(3),
        transfer_fee DECIMAL(15,2) DEFAULT 0.00,
        status ENUM('pending', 'completed', 'failed', 'cancelled') DEFAULT 'pending',
        description TEXT,
        reference_id VARCHAR(100) UNIQUE,
        created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
        completed_at TIMESTAMP NULL,
        FOREIGN KEY (from_user_id) REFERENCES users(id) ON DELETE CASCADE,
        FOREIGN KEY (to_user_id) REFERENCES users(id) ON DELETE CASCADE,
        INDEX idx_from_user (from_user_id),
        INDEX idx_to_user (to_user_id),
        INDEX idx_currency_code (currency_code),
        INDEX idx_status (status),
        INDEX idx_created_at (created_at),
        INDEX idx_reference_id (reference_id)
      )
    `);
    console.log('✅ User transfers table created/verified!');

    // ── stripe_customers ─────────────────────────────────────────────────────
    console.log('Creating Stripe customers table...');
    await connection.execute(`
      CREATE TABLE IF NOT EXISTS stripe_customers (
        id INT AUTO_INCREMENT PRIMARY KEY,
        user_id INT NOT NULL,
        stripe_customer_id VARCHAR(255) NOT NULL UNIQUE,
        email VARCHAR(255) NOT NULL,
        currency VARCHAR(3) NOT NULL DEFAULT 'USD',
        created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
        updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
        FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE,
        INDEX idx_user_id (user_id),
        INDEX idx_stripe_customer_id (stripe_customer_id),
        INDEX idx_currency (currency),
        INDEX idx_email (email),
        UNIQUE KEY unique_user_currency_customer (user_id, currency)
      )
    `);
    console.log('✅ Stripe customers table created/verified!');

    // ── user_payment_methods ─────────────────────────────────────────────────
    console.log('Creating user payment methods table...');
    await connection.execute(`
      CREATE TABLE IF NOT EXISTS user_payment_methods (
        id INT AUTO_INCREMENT PRIMARY KEY,
        user_id INT NOT NULL,
        payment_method_id VARCHAR(255) NOT NULL UNIQUE,
        payment_method_type VARCHAR(50) DEFAULT 'card',
        card_brand VARCHAR(50),
        card_last4 VARCHAR(4),
        card_exp_month INT,
        card_exp_year INT,
        currency VARCHAR(3) NOT NULL DEFAULT 'USD',
        is_default BOOLEAN DEFAULT FALSE,
        is_active BOOLEAN DEFAULT TRUE,
        created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
        updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
        FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE,
        INDEX idx_user_id (user_id),
        INDEX idx_payment_method_id (payment_method_id),
        INDEX idx_currency (currency),
        INDEX idx_card_brand (card_brand),
        INDEX idx_is_active (is_active),
        INDEX idx_is_default (is_default),
        INDEX idx_user_currency (user_id, currency)
      )
    `);
    console.log('✅ User payment methods table created/verified!');

    // ── stripe_transactions ──────────────────────────────────────────────────
    console.log('Creating Stripe transactions table...');
    await connection.execute(`
      CREATE TABLE IF NOT EXISTS stripe_transactions (
        id INT AUTO_INCREMENT PRIMARY KEY,
        user_id INT NOT NULL,
        payment_intent_id VARCHAR(255) NOT NULL UNIQUE,
        amount INT NOT NULL,
        currency VARCHAR(3) NOT NULL,
        status VARCHAR(50) NOT NULL,
        payment_method_id VARCHAR(255),
        transaction_type VARCHAR(50) DEFAULT 'topup',
        description TEXT,
        metadata JSON,
        stripe_created TIMESTAMP,
        created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
        updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
        FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE,
        INDEX idx_user_id (user_id),
        INDEX idx_payment_intent_id (payment_intent_id),
        INDEX idx_currency (currency),
        INDEX idx_status (status),
        INDEX idx_transaction_type (transaction_type),
        INDEX idx_payment_method_id (payment_method_id),
        INDEX idx_created_at (created_at),
        INDEX idx_stripe_created (stripe_created)
      )
    `);
    console.log('✅ Stripe transactions table created/verified!');

    // ── shared_wallets ───────────────────────────────────────────────────────
    console.log('Creating shared wallets table...');
    await connection.execute(`
      CREATE TABLE IF NOT EXISTS shared_wallets (
        id INT AUTO_INCREMENT PRIMARY KEY,
        wallet_id VARCHAR(50) UNIQUE NOT NULL,
        name VARCHAR(100) NOT NULL,
        currency_code VARCHAR(10) NOT NULL,
        balance DECIMAL(15, 2) DEFAULT 0.00,
        status ENUM('pending', 'active', 'closing', 'closed') DEFAULT 'pending',
        created_by INT NOT NULL,
        created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
        updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
        FOREIGN KEY (created_by) REFERENCES users(id),
        INDEX idx_created_by (created_by),
        INDEX idx_status (status)
      )
    `);
    console.log('✅ Shared wallets table created/verified!');

    // ── shared_wallet_members ────────────────────────────────────────────────
    console.log('Creating shared wallet members table...');
    await connection.execute(`
      CREATE TABLE IF NOT EXISTS shared_wallet_members (
        id INT AUTO_INCREMENT PRIMARY KEY,
        wallet_id VARCHAR(50) NOT NULL,
        user_id INT NOT NULL,
        role ENUM('owner', 'member') DEFAULT 'member',
        status ENUM('pending', 'active', 'left') DEFAULT 'pending',
        joined_at TIMESTAMP NULL,
        created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
        UNIQUE KEY unique_member (wallet_id, user_id),
        FOREIGN KEY (wallet_id) REFERENCES shared_wallets(wallet_id),
        FOREIGN KEY (user_id) REFERENCES users(id),
        INDEX idx_wallet_id (wallet_id),
        INDEX idx_user_id (user_id),
        INDEX idx_status (status)
      )
    `);
    console.log('✅ Shared wallet members table created/verified!');

    // ── shared_wallet_transactions ───────────────────────────────────────────
    console.log('Creating shared wallet transactions table...');
    await connection.execute(`
      CREATE TABLE IF NOT EXISTS shared_wallet_transactions (
        id INT AUTO_INCREMENT PRIMARY KEY,
        wallet_id VARCHAR(50) NOT NULL,
        user_id INT NOT NULL,
        type ENUM('topup', 'expense', 'withdrawal') NOT NULL,
        amount DECIMAL(15, 2) NOT NULL,
        description VARCHAR(255),
        reference_id VARCHAR(50) UNIQUE,
        split_type ENUM('equal', 'none') DEFAULT 'none',
        created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
        FOREIGN KEY (wallet_id) REFERENCES shared_wallets(wallet_id),
        FOREIGN KEY (user_id) REFERENCES users(id),
        INDEX idx_wallet_id (wallet_id),
        INDEX idx_user_id (user_id),
        INDEX idx_type (type),
        INDEX idx_created_at (created_at)
      )
    `);

    // ── shared_wallet_close_requests ─────────────────────────────────────────
    console.log('Creating shared wallet close requests table...');
    await connection.execute(`
  CREATE TABLE IF NOT EXISTS shared_wallet_close_requests (
    id                INT AUTO_INCREMENT PRIMARY KEY,
    wallet_id         VARCHAR(50) NOT NULL,
    initiated_by      INT NOT NULL,
    distribution_mode VARCHAR(32) NOT NULL,
    distribution_json TEXT NOT NULL,
    status            ENUM('pending','completed','rejected','cancelled') DEFAULT 'pending',
    created_at        TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at        TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    FOREIGN KEY (wallet_id) REFERENCES shared_wallets(wallet_id)
  )
`);
    console.log('✅ Shared wallet close requests table created/verified!');

    // ── shared_wallet_close_votes ─────────────────────────────────────────────
    console.log('Creating shared wallet close votes table...');
    await connection.execute(`
  CREATE TABLE IF NOT EXISTS shared_wallet_close_votes (
    id          INT AUTO_INCREMENT PRIMARY KEY,
    request_id  INT NOT NULL,
    user_id     INT NOT NULL,
    vote        ENUM('approve','reject') NULL DEFAULT NULL,
    voted_at    TIMESTAMP NULL,
    UNIQUE KEY uq_request_user (request_id, user_id),
    FOREIGN KEY (request_id) REFERENCES shared_wallet_close_requests(id)
  )
`);
    console.log('✅ Shared wallet close votes table created/verified!');
    console.log('✅ Shared wallet transactions table created/verified!');
    // ── Migration: add reject columns to shared_wallet_close_votes ───────────
    console.log('Checking shared_wallet_close_votes for reject columns...');
    try {
      const rejectColumns = [
        {
          name: 'reject_reason',
          sql: `ALTER TABLE shared_wallet_close_votes ADD COLUMN reject_reason TEXT NULL`
        },
        {
          name: 'reject_mode',
          sql: `ALTER TABLE shared_wallet_close_votes ADD COLUMN reject_mode VARCHAR(50) NULL`
        },
      ];
      for (const col of rejectColumns) {
        const [existing] = await connection.execute(
          `SELECT COLUMN_NAME FROM INFORMATION_SCHEMA.COLUMNS
       WHERE TABLE_SCHEMA = DATABASE()
         AND TABLE_NAME = 'shared_wallet_close_votes'
         AND COLUMN_NAME = ?`,
          [col.name]
        );
        if (existing.length === 0) {
          await connection.execute(col.sql);
          console.log(`  ✅ Added column: ${col.name}`);
        } else {
          console.log(`  ✓ Already exists: ${col.name}`);
        }
      }
    } catch (e) {
      console.log('⚠️ shared_wallet_close_votes migration (non-fatal):', e.message);
    }

    // ── shared_wallet_notifications ───────────────────────────────────────────
    console.log('Creating shared wallet notifications table...');
    await connection.execute(`
      CREATE TABLE IF NOT EXISTS shared_wallet_notifications (
        id         INT AUTO_INCREMENT PRIMARY KEY,
        wallet_id  VARCHAR(64) NOT NULL,
        user_id    INT NOT NULL,
        title      VARCHAR(255) NOT NULL,
        body       TEXT NOT NULL,
        type       VARCHAR(32) NOT NULL,
        is_read    TINYINT DEFAULT 0,
        created_at DATETIME DEFAULT NOW(),
        INDEX idx_user   (user_id),
        INDEX idx_wallet (wallet_id),
        FOREIGN KEY (wallet_id) REFERENCES shared_wallets(wallet_id) ON DELETE CASCADE,
        FOREIGN KEY (user_id)   REFERENCES users(id) ON DELETE CASCADE
      )
    `);
    console.log('✅ Shared wallet notifications table created/verified!');

    // ── user_notifications ────────────────────────────────────────────────────
    console.log('Creating user notifications table...');
    await connection.execute(`
  CREATE TABLE IF NOT EXISTS user_notifications (
    id         INT AUTO_INCREMENT PRIMARY KEY,
    user_id    INT NOT NULL,
    title      VARCHAR(255) NOT NULL,
    body       TEXT NOT NULL,
    type       VARCHAR(32) NOT NULL DEFAULT 'transfer',
    is_read    TINYINT DEFAULT 0,
    created_at DATETIME DEFAULT NOW(),
    INDEX idx_user_id (user_id),
    INDEX idx_is_read (is_read),
    FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
  )
`);
    console.log('✅ User notifications table created/verified!');
    // ── split_bills ───────────────────────────────────────────────────────────────
    console.log('Creating split bills table...');
    await connection.execute(`
  CREATE TABLE IF NOT EXISTS split_bills (
    id            INT AUTO_INCREMENT PRIMARY KEY,
    bill_id       VARCHAR(50) UNIQUE NOT NULL,
    created_by    INT NOT NULL,
    title         VARCHAR(100) NOT NULL,
    currency_code VARCHAR(3) NOT NULL,
    total_amount  DECIMAL(15,2) NOT NULL DEFAULT 0.00,
    service_charge_pct DECIMAL(5,2) DEFAULT 0.00,
    tax_pct            DECIMAL(5,2) DEFAULT 0.00,
    status        ENUM('open','settled','cancelled') DEFAULT 'open',
    receipt_image TEXT NULL,
    created_at    TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at    TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    FOREIGN KEY (created_by) REFERENCES users(id),
    INDEX idx_created_by (created_by),
    INDEX idx_status (status)
  )
`);
    console.log('✅ Split bills table created/verified!');

    // ── split_bill_items ──────────────────────────────────────────────────────────
    console.log('Creating split bill items table...');
    await connection.execute(`
  CREATE TABLE IF NOT EXISTS split_bill_items (
    id       INT AUTO_INCREMENT PRIMARY KEY,
    bill_id  VARCHAR(50) NOT NULL,
    name     VARCHAR(150) NOT NULL,
    price    DECIMAL(15,2) NOT NULL,
    quantity INT NOT NULL DEFAULT 1,
    FOREIGN KEY (bill_id) REFERENCES split_bills(bill_id),
    INDEX idx_bill_id (bill_id)
  )
`);
    console.log('✅ Split bill items table created/verified!');

    // ── split_bill_members ────────────────────────────────────────────────────────
    console.log('Creating split bill members table...');
    await connection.execute(`
  CREATE TABLE IF NOT EXISTS split_bill_members (
    id           INT AUTO_INCREMENT PRIMARY KEY,
    bill_id      VARCHAR(50) NOT NULL,
    user_id      INT NOT NULL,
    amount_owed  DECIMAL(15,2) DEFAULT 0.00,
    status       ENUM('pending','paid') DEFAULT 'pending',
    paid_at      TIMESTAMP NULL,
    UNIQUE KEY uq_bill_member (bill_id, user_id),
    FOREIGN KEY (bill_id) REFERENCES split_bills(bill_id),
    FOREIGN KEY (user_id) REFERENCES users(id),
    INDEX idx_bill_id (bill_id),
    INDEX idx_user_id (user_id)
  )
`);
    console.log('✅ Split bill members table created/verified!');

    // ── split_bill_item_selections ────────────────────────────────────────────────
    console.log('Creating split bill item selections table...');
    await connection.execute(`
  CREATE TABLE IF NOT EXISTS split_bill_item_selections (
    id       INT AUTO_INCREMENT PRIMARY KEY,
    bill_id  VARCHAR(50) NOT NULL,
    item_id  INT NOT NULL,
    user_id  INT NOT NULL,
    quantity INT NOT NULL DEFAULT 1,
    UNIQUE KEY uq_item_user (bill_id, item_id, user_id),
    FOREIGN KEY (bill_id) REFERENCES split_bills(bill_id),
    FOREIGN KEY (item_id) REFERENCES split_bill_items(id),
    FOREIGN KEY (user_id) REFERENCES users(id)
  )
`);
    console.log('✅ Split bill item selections table created/verified!');

    // ── user_currency_limits ─────────────────────────────────────────────────
    console.log('Creating user currency limits table...');
    await connection.execute(`
  CREATE TABLE IF NOT EXISTS user_currency_limits (
    id INT AUTO_INCREMENT PRIMARY KEY,
    user_id INT NOT NULL,
    currency_code VARCHAR(3) NOT NULL,
    per_payment_limit DECIMAL(15,2) DEFAULT 1000.00,
    daily_payment_limit DECIMAL(15,2) DEFAULT 5000.00,
    per_transfer_limit DECIMAL(15,2) DEFAULT 5000.00,
    daily_transfer_limit DECIMAL(15,2) DEFAULT 10000.00,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    UNIQUE KEY uq_user_currency_limit (user_id, currency_code),
    FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
  )
`);
    console.log('✅ User currency limits table created/verified!');



    // ── BLOCK 1: Add face columns to users ──────────────────────────────────────
    console.log('Checking users table for face columns...');
    try {
      const faceColumns = ['face_descriptor', 'is_verified', 'verified_at'];
      for (const col of faceColumns) {
        const [existing] = await connection.execute(
          `SELECT COLUMN_NAME FROM INFORMATION_SCHEMA.COLUMNS
       WHERE TABLE_SCHEMA = DATABASE()
         AND TABLE_NAME = 'users'
         AND COLUMN_NAME = ?`,
          [col]
        );
        if (existing.length === 0) {
          let sql;
          if (col === 'face_descriptor') {
            sql = 'ALTER TABLE users ADD COLUMN face_descriptor JSON NULL';
          } else if (col === 'is_verified') {
            sql = 'ALTER TABLE users ADD COLUMN is_verified BOOLEAN NOT NULL DEFAULT FALSE';
          } else if (col === 'verified_at') {
            sql = 'ALTER TABLE users ADD COLUMN verified_at TIMESTAMP NULL';
          }
          await connection.execute(sql);
          console.log(`  ✅ Added column: ${col}`);
        } else {
          console.log(`  ✓ Already exists: ${col}`);
        }
      }
    } catch (e) {
      console.log('⚠️ Face column migration (non-fatal):', e.message);
    }

    // ── BLOCK 2: Create face_verify_logs table ──────────────────────────────────
    console.log('Creating face verify logs table...');
    await connection.execute(`
  CREATE TABLE IF NOT EXISTS face_verify_logs (
    id                 INT AUTO_INCREMENT PRIMARY KEY,
    user_id            INT NOT NULL,
    similarity         DECIMAL(8,6) NOT NULL,
    euclidean_distance DECIMAL(8,6) NOT NULL,
    result             BOOLEAN NOT NULL,
    created_at         TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE,
    INDEX idx_user_id    (user_id),
    INDEX idx_created_at (created_at)
  )
`);
    console.log('✅ Face verify logs table created/verified!');


    // ── Triggers ─────────────────────────────────────────────────────────────
    console.log('Creating triggers...');
    try {
      await connection.execute('DROP TRIGGER IF EXISTS ensure_single_default_currency');
      await connection.execute('DROP TRIGGER IF EXISTS update_default_payment_method_per_currency');
      await connection.execute('DROP TRIGGER IF EXISTS insert_default_payment_method_per_currency');

      await connection.execute(`
        CREATE TRIGGER ensure_single_default_currency
        BEFORE UPDATE ON user_currency_accounts
        FOR EACH ROW
        BEGIN
          IF NEW.is_default = TRUE AND OLD.is_default = FALSE THEN
            UPDATE user_currency_accounts 
            SET is_default = FALSE 
            WHERE user_id = NEW.user_id AND id != NEW.id AND is_active = TRUE;
          END IF;
        END
      `);

      await connection.execute(`
        CREATE TRIGGER update_default_payment_method_per_currency
        BEFORE UPDATE ON user_payment_methods
        FOR EACH ROW
        BEGIN
          IF NEW.is_default = TRUE AND OLD.is_default = FALSE THEN
            UPDATE user_payment_methods 
            SET is_default = FALSE 
            WHERE user_id = NEW.user_id AND currency = NEW.currency AND id != NEW.id AND is_active = TRUE;
          END IF;
        END
      `);

      await connection.execute(`
        CREATE TRIGGER insert_default_payment_method_per_currency
        BEFORE INSERT ON user_payment_methods
        FOR EACH ROW
        BEGIN
          IF NEW.is_default = TRUE THEN
            UPDATE user_payment_methods 
            SET is_default = FALSE 
            WHERE user_id = NEW.user_id AND currency = NEW.currency AND is_active = TRUE;
          END IF;
        END
      `);

      console.log('✅ Triggers created/verified!');
    } catch (triggerError) {
      console.log('⚠️ Trigger creation skipped:', triggerError.message);
    }

    // ── Migrations: add missing columns to existing tables ───────────────────
    console.log('Running column migrations...');

    // stripe_customers.currency
    try {
      const [customerColumns] = await connection.execute(
        `SELECT COLUMN_NAME FROM INFORMATION_SCHEMA.COLUMNS 
         WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = 'stripe_customers' AND COLUMN_NAME = 'currency'`
      );
      if (customerColumns.length === 0) {
        await connection.execute(`
          ALTER TABLE stripe_customers 
          ADD COLUMN currency VARCHAR(3) NOT NULL DEFAULT 'USD' AFTER email,
          ADD INDEX idx_currency (currency)
        `);
        try {
          await connection.execute(`
            ALTER TABLE stripe_customers ADD UNIQUE KEY unique_user_currency_customer (user_id, currency)
          `);
        } catch (_) { }
        console.log('✅ Added currency to stripe_customers');
      }
    } catch (e) {
      console.log('⚠️ stripe_customers migration:', e.message);
    }

    // user_payment_methods.currency
    try {
      const [pmColumns] = await connection.execute(
        `SELECT COLUMN_NAME FROM INFORMATION_SCHEMA.COLUMNS 
         WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = 'user_payment_methods' AND COLUMN_NAME = 'currency'`
      );
      if (pmColumns.length === 0) {
        await connection.execute(`
          ALTER TABLE user_payment_methods 
          ADD COLUMN currency VARCHAR(3) NOT NULL DEFAULT 'USD' AFTER card_exp_year,
          ADD INDEX idx_currency (currency),
          ADD INDEX idx_user_currency (user_id, currency)
        `);
        console.log('✅ Added currency to user_payment_methods');
      }
    } catch (e) {
      console.log('⚠️ user_payment_methods migration:', e.message);
    }

    // ── CRITICAL: Migrate user_transactions missing columns ──────────────────
    console.log('Checking user_transactions for missing columns...');
    try {
      const txMigrateColumns = [
        {
          name: 'stripe_payment_intent_id',
          sql: `ALTER TABLE user_transactions 
                ADD COLUMN stripe_payment_intent_id VARCHAR(255) NULL`
        },
        {
          name: 'payment_processor',
          sql: `ALTER TABLE user_transactions 
                ADD COLUMN payment_processor VARCHAR(50) DEFAULT 'manual'`
        },
        {
          name: 'reference_id',
          sql: `ALTER TABLE user_transactions 
                ADD COLUMN reference_id VARCHAR(100) NULL`
        },
      ];

      for (const col of txMigrateColumns) {
        const [existing] = await connection.execute(
          `SELECT COLUMN_NAME FROM INFORMATION_SCHEMA.COLUMNS 
           WHERE TABLE_SCHEMA = DATABASE() 
             AND TABLE_NAME = 'user_transactions' 
             AND COLUMN_NAME = ?`,
          [col.name]
        );

        if (existing.length === 0) {
          console.log(`  ➕ Adding column: ${col.name}`);
          await connection.execute(col.sql);

          // Add index separately to avoid issues
          try {
            if (col.name === 'stripe_payment_intent_id') {
              await connection.execute(`
                ALTER TABLE user_transactions ADD INDEX idx_stripe_payment_intent_id (stripe_payment_intent_id)
              `);
            } else if (col.name === 'payment_processor') {
              await connection.execute(`
                ALTER TABLE user_transactions ADD INDEX idx_payment_processor (payment_processor)
              `);
            } else if (col.name === 'reference_id') {
              await connection.execute(`
                ALTER TABLE user_transactions ADD INDEX idx_reference_id (reference_id)
              `);
            }
          } catch (idxErr) {
            console.log(`  ⚠️ Index for ${col.name} skipped:`, idxErr.message);
          }

          console.log(`  ✅ Added: ${col.name}`);
        } else {
          console.log(`  ✓ Already exists: ${col.name}`);
        }
      }
      console.log('✅ user_transactions migration complete!');
    } catch (txMigErr) {
      console.log('⚠️ user_transactions migration error (non-fatal):', txMigErr.message);
    }

    // ── Misc index migrations ─────────────────────────────────────────────────
    const indexes = [
      { table: 'stripe_transactions', column: 'currency', index: 'idx_currency' },
      { table: 'user_currency_accounts', column: 'payment_processor', index: 'idx_payment_processor' },
      { table: 'users', column: 'country', index: 'idx_country' }
    ];

    for (const { table, column, index } of indexes) {
      try {
        const [existingIndexes] = await connection.execute(
          `SHOW INDEX FROM ${table} WHERE Key_name = '${index}'`
        );
        if (existingIndexes.length === 0) {
          await connection.execute(`ALTER TABLE ${table} ADD INDEX ${index} (${column})`);
          console.log(`✅ Added index ${index} to ${table}`);
        }
      } catch (indexError) {
        console.log(`⚠️ Index ${index} on ${table}:`, indexError.message);
      }
    }

    connection.release();

    console.log('');
    console.log('✅ Database initialization completed!');
    console.log('📊 Tables: users, email_verification_tokens, password_reset_tokens,');
    console.log('           user_currency_accounts, user_transactions, user_transfers,');
    console.log('           stripe_customers, user_payment_methods, stripe_transactions');
    console.log('🌍 Supported currencies: MYR, USD, SGD, JPY, HKD, THB, AUD, GBP, CAD');

  } catch (error) {
    console.error('❌ Database initialization failed:', error);
    throw error;
  }
}

async function testConnection() {
  try {
    const connection = await pool.getConnection();
    console.log('✅ Database connection successful!');
    connection.release();
    return true;
  } catch (error) {
    console.error('❌ Database connection failed:', error);
    return false;
  }
}

module.exports = {
  app,
  pool,
  emailTransporter,
  initializeDatabase,
  testConnection,
  PORT
};