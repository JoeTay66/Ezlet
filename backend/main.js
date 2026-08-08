// main.js - Multi-Account Version
const { app, pool, emailTransporter, initializeDatabase, PORT } = require('./server');
const { setupAuthRoutes } = require('./auth-routes');
const { setupUserRoutes } = require('./user-routes');
const { setupPasswordResetRoutes } = require('./password-reset-routes');
const { setupPasswordResetWeb } = require('./password-reset-web');
const { setupUserCurrencyRoutes } = require('./user-currency-routes');
const { setupExchangeRateService } = require('./exchange-rate-service');
const { setupTransferRoutes } = require('./transfer-routes');
const { setupMultiAccountStripeRoutes } = require('./stripe-routes');
const { setupConversionRoutes } = require('./conversion-routes');
const { setupSharedWalletRoutes } = require('./shared-wallet-routes');
const { setupSplitBillRoutes } = require('./split-bill-routes');
const { setupQRRoutes } = require('./qr-routes');
const { setupContactsRoutes } = require('./contacts-routes');
const { setupFaceRoutes } = require('./face-routes');
const { setupSharedWalletLimitRoutes } = require('./shared-wallet-limits-routes');


const cron = require('node-cron'); // 确保引入了 cron
const axios = require('axios');    // 确保引入了 axios

// Debug: Check if imports worked
console.log('Checking imports...');
console.log('app:', typeof app);
console.log('pool:', typeof pool);
console.log('setupAuthRoutes:', typeof setupAuthRoutes);
console.log('setupUserRoutes:', typeof setupUserRoutes);
console.log('setupExchangeRateService:', typeof setupExchangeRateService);
console.log('setupMultiAccountStripeRoutes:', typeof setupMultiAccountStripeRoutes);

// Only proceed if all imports are successful
if (!app) {
  console.error('❌ Failed to import app from server.js');
  process.exit(1);
}

if (!setupAuthRoutes) {
  console.error('❌ Failed to import setupAuthRoutes from auth-routes.js');
  process.exit(1);
}

if (!setupExchangeRateService) {
  console.error('❌ Failed to import setupExchangeRateService from exchange-rate-service.js');
  process.exit(1);
}

if (!setupMultiAccountStripeRoutes) {
  console.error('❌ Failed to import setupMultiAccountStripeRoutes from stripe-routes.js');
  process.exit(1);
}

// Set up all routes
try {
  console.log('Setting up routes...');

  setupAuthRoutes(app, pool, emailTransporter, PORT);
  console.log('✅ Auth routes setup complete');

  setupTransferRoutes(app, pool);
  console.log('✅ Transfer routes setup complete');

  setupUserRoutes(app, pool);
  console.log('✅ User routes setup complete');

  setupPasswordResetRoutes(app, pool, emailTransporter, PORT);
  console.log('✅ Password reset routes setup complete');

  setupPasswordResetWeb(app, pool);
  console.log('✅ Password reset web setup complete');

  setupUserCurrencyRoutes(app, pool);
  console.log('✅ User currency routes setup complete');

  setupExchangeRateService(app, pool);
  console.log('✅ Exchange Rate Service setup complete');

  setupSharedWalletLimitRoutes(app, pool);
  console.log('✅ Shared wallet routes setup complete');

  setupSharedWalletRoutes(app, pool);
  console.log('✅ Shared wallet routes setup complete');

  setupSplitBillRoutes(app, pool);
  console.log('✅ Split bill routes setup complete');

  setupQRRoutes(app);
  console.log('✅ QR routes setup complete');

  setupContactsRoutes(app, pool);
  console.log('✅ Contacts routes setup complete');

  setupFaceRoutes(app, pool);
  console.log('✅ Face routes setup complete');

  // UPDATED: Call the new multi-account function
  setupMultiAccountStripeRoutes(app, pool);
  console.log('✅ Multi-Account Stripe routes setup complete');

  setupConversionRoutes(app, pool);
  console.log('✅ Conversion routes setup complete');

  // ── User Notifications ─────────────────────────────────────────────────────
  app.get('/api/users/:userId/notifications', async (req, res) => {
    const { userId } = req.params;
    try {
      const [notifications] = await pool.query(
        `SELECT id, title, body, type, is_read, created_at
       FROM user_notifications
       WHERE user_id = ?
       ORDER BY created_at DESC
       LIMIT 50`,
        [userId]
      );
      res.json({ notifications });
    } catch (err) {
      console.error('Get user notifications error:', err);
      res.status(500).json({ error: 'Failed to get notifications' });
    }
  });

  app.put('/api/users/:userId/notifications/read', async (req, res) => {
    const { userId } = req.params;
    try {
      await pool.query(
        `UPDATE user_notifications SET is_read = 1
       WHERE user_id = ? AND is_read = 0`,
        [userId]
      );
      res.json({ success: true });
    } catch (err) {
      console.error('Mark notifications read error:', err);
      res.status(500).json({ error: 'Failed to mark as read' });
    }
  });

} catch (error) {
  console.error('❌ Error setting up routes:', error);
  process.exit(1);
}

// Start server
async function startServer() {
  try {
    await initializeDatabase();

    app.listen(PORT, '0.0.0.0', () => {

      console.log(`🚀 Server running on http://localhost:${PORT}`);

      const runDailyExchangeSave = async () => {
        try {
          console.log('⏰ Running scheduled exchange rate update...');
          // 使用 localhost 调用你自己刚刚 setup 的接口
          const response = await axios.post(`http://127.0.0.1:${PORT}/api/internal/save-daily-rates`);
          console.log('✅ Daily rates saved via Cron:', response.data);
        } catch (error) {
          console.error('❌ Cron Job Failed:', error.message);
        }
      };
      runDailyExchangeSave();

      // 3. 设置定时计划：每天凌晨 00:01 运行
      // 语法：分(0-59) 时(0-23) 日 月 周
      cron.schedule('1 0 * * *', () => {
        runDailyExchangeSave();
      }, {
        timezone: "Asia/Kuala_Lumpur" // 设置为你所在的马来西亚时区
      });

      console.log('📅 Scheduled Task: Daily exchange rate update set for 00:01 AM');
      console.log(`📧 Gmail login available at /api/login-email`);
      console.log('');
      console.log('📋 Available API Endpoints:');
      console.log('');
      console.log('  🔐 Authentication:');
      console.log('    POST /api/login-email - Gmail login');
      console.log('    POST /api/login - Username login');
      console.log('    POST /api/send-verification-email - Send email verification');
      console.log('    GET  /api/verify-email/:token - Verify email');
      console.log('    POST /api/check-verification-status - Check email verification');
      console.log('');
      console.log('  👤 User Management:');
      console.log('    POST /api/users - Create user');
      console.log('    GET  /api/users - Get all users');
      console.log('    GET  /api/users/:id - Get single user');
      console.log('    PUT  /api/users/:id - Update user');
      console.log('    DELETE /api/users/:id - Delete user');
      console.log('    POST /api/check-phone-availability - Check phone availability');
      console.log('    POST /api/check-user-data-availability - Check user data availability');
      console.log('');
      console.log('  🔑 Password Reset:');
      console.log('    POST /api/request-password-reset - Request password reset');
      console.log('    GET  /api/verify-reset-token/:token - Verify reset token');
      console.log('    POST /api/reset-password - Reset password with token');
      console.log('    GET  /reset-password/:token - Web interface for password reset');
      console.log('');
      console.log('  💱 EXCHANGE RATE API - Using exchangerate-api.com:');
      console.log('    GET  /api/rates/:baseCurrency - Get real-time exchange rates');
      console.log('    POST /api/convert - Convert currency amounts');
      console.log('    GET  /api/country/:name/currency - Get default currency for country');
      console.log('    POST /api/calculate-total-balance - Calculate total balance in main currency');
      console.log('');
      console.log('  🏦 User Currency Accounts:');
      console.log('    GET    /api/users/:userId/currencies - Get user currency accounts');
      console.log('    POST   /api/users/:userId/currencies - Create new currency account');
      console.log('    PUT    /api/users/:userId/currencies/:currencyCode - Update currency account');
      console.log('    DELETE /api/users/:userId/currencies/:currencyCode - Close currency account');
      console.log('    POST   /api/users/:userId/currencies/:currencyCode/add - Add money to account');
      console.log('    GET    /api/users/:userId/transactions - Get transaction history');
      console.log('    GET    /api/users/:userId/total-balance - Get total balance summary');
      console.log('');
      console.log('  💳 MULTI-ACCOUNT STRIPE PAYMENT API:');
      console.log('    POST   /api/stripe/webhook - Multi-account webhook endpoint (RAW BODY)');
      console.log('    POST   /api/stripe/create-setup-intent - Create setup intent (requires currency)');
      console.log('    POST   /api/stripe/confirm-setup-intent - Confirm setup intent (requires currency)');
      console.log('    GET    /api/stripe/payment-methods/:userId/:currency - Get payment methods by currency');
      console.log('    POST   /api/stripe/create-payment-intent - Create payment intent (direct currency)');
      console.log('');
      console.log('🏦 STRIPE MULTI-ACCOUNT SETUP:');
      console.log('   💳 MYR Account: pk_test_51S4mlTHjJEAKRI1D...');
      console.log('   💵 USD Account: pk_test_51S5OCtLGJU7XxNez...');
      console.log('   🔧 Direct currency processing - no conversion');
      console.log('   📊 Net amount after fees credited to user balance');
      console.log('   ⚡ Multi-webhook support for both accounts');
      console.log('');
      console.log('🔧 Using exchangerate-api.com with API key: 3bdce987b5343389594ffdbd');
      console.log('💰 Total balance calculation uses real exchange rates');
      console.log('📊 Transfer calculator uses real exchange rates');
    });
  } catch (error) {
    console.error('❌ Failed to start server:', error);
    process.exit(1);
  }
}

startServer();