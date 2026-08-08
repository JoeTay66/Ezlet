// stripe-routes.js - Multi-Account Version (MYR + USD) - FIXED
const stripe = require('stripe');

const STRIPE_ACCOUNTS = {
  MYR: {
    secretKey: process.env.STRIPE_MYR_SECRET_KEY,
    publishableKey: process.env.STRIPE_MYR_PUBLISHABLE_KEY,
    webhookSecret: process.env.STRIPE_MYR_WEBHOOK_SECRET,
    currency: 'MYR'
  },
  USD: {
    secretKey: process.env.STRIPE_USD_SECRET_KEY,
    publishableKey: process.env.STRIPE_USD_PUBLISHABLE_KEY,
    webhookSecret: process.env.STRIPE_USD_WEBHOOK_SECRET,
    currency: 'USD'
  },
  SGD: {
    secretKey: process.env.STRIPE_SGD_SECRET_KEY,
    publishableKey: process.env.STRIPE_SGD_PUBLISHABLE_KEY,
    currency: 'SGD'
  },
  JPY: {
    secretKey: process.env.STRIPE_JPY_SECRET_KEY,
    publishableKey: process.env.STRIPE_JPY_PUBLISHABLE_KEY,
    currency: 'JPY'
  },
  THB: {
    secretKey: process.env.STRIPE_THB_SECRET_KEY,
    publishableKey: process.env.STRIPE_THB_PUBLISHABLE_KEY,
    currency: 'THB'
  },
  AUD: {
    secretKey: process.env.STRIPE_AUD_SECRET_KEY,
    publishableKey: process.env.STRIPE_AUD_PUBLISHABLE_KEY,
    currency: 'AUD'
  },
  CAD: {
    secretKey: process.env.STRIPE_CAD_SECRET_KEY,
    publishableKey: process.env.STRIPE_CAD_PUBLISHABLE_KEY,
    currency: 'CAD'
  },
  GBP: {
    secretKey: process.env.STRIPE_GBP_SECRET_KEY,
    publishableKey: process.env.STRIPE_GBP_PUBLISHABLE_KEY,
    currency: 'GBP'
  },
  HKD: {
    secretKey: process.env.STRIPE_HKD_SECRET_KEY,
    publishableKey: process.env.STRIPE_HKD_PUBLISHABLE_KEY,
    currency: 'HKD'
  }
};

const stripeInstances = {
  MYR: stripe(STRIPE_ACCOUNTS.MYR.secretKey),
  USD: stripe(STRIPE_ACCOUNTS.USD.secretKey),
  SGD: stripe(STRIPE_ACCOUNTS.SGD.secretKey),
  THB: stripe(STRIPE_ACCOUNTS.THB.secretKey),
  JPY: stripe(STRIPE_ACCOUNTS.JPY.secretKey),
  HKD: stripe(STRIPE_ACCOUNTS.HKD.secretKey),
  AUD: stripe(STRIPE_ACCOUNTS.AUD.secretKey),
  GBP: stripe(STRIPE_ACCOUNTS.GBP.secretKey),
  CAD: stripe(STRIPE_ACCOUNTS.CAD.secretKey)
};

function getStripeConfig(currency) {
  const normalizedCurrency = currency.toUpperCase();
  if (!STRIPE_ACCOUNTS[normalizedCurrency]) {
    throw new Error(`Unsupported currency: ${currency}. Supported: MYR, USD`);
  }
  return {
    stripe: stripeInstances[normalizedCurrency],
    config: STRIPE_ACCOUNTS[normalizedCurrency]
  };
}

function setupMultiAccountStripeRoutes(app, pool) {

  // Webhook endpoint
  app.post('/api/stripe/webhook', async (req, res) => {
    const sig = req.headers['stripe-signature'];
    let event;
    let currency;

    for (const [curr, config] of Object.entries(STRIPE_ACCOUNTS)) {
      try {
        const stripeInstance = stripeInstances[curr];
        event = stripeInstance.webhooks.constructEvent(req.body, sig, config.webhookSecret);
        currency = curr;
        break;
      } catch (err) {
        continue;
      }
    }

    if (!event) {
      console.error('❌ Webhook signature verification failed for all accounts');
      return res.status(400).send('Webhook Error: No matching signature found');
    }

    console.log(`📨 Received Stripe webhook event: ${event.type} for ${currency} account`);

    try {
      switch (event.type) {
        case 'payment_intent.succeeded':
          await handlePaymentSucceeded(event.data.object, pool, currency);
          break;
        case 'payment_intent.payment_failed':
          await handlePaymentFailed(event.data.object, pool, currency);
          break;
        default:
          console.log(`Unhandled event type: ${event.type}`);
      }
    } catch (error) {
      console.error('❌ Error processing webhook:', error);
      return res.status(500).send('Webhook processing failed');
    }

    res.json({ received: true });
  });

  // Create setup intent
  app.post('/api/stripe/create-setup-intent', async (req, res) => {
    try {
      const { user_id, currency } = req.body;

      if (!user_id || !currency) {
        return res.status(400).json({ success: false, error: 'User ID and currency are required' });
      }

      const normalizedCurrency = currency.toUpperCase();
      const { stripe: stripeInstance, config } = getStripeConfig(normalizedCurrency);
      let stripeCustomer = await getOrCreateStripeCustomer(user_id, normalizedCurrency, pool);

      const ephemeralKey = await stripeInstance.ephemeralKeys.create(
        { customer: stripeCustomer.stripe_customer_id },
        { apiVersion: '2022-11-15' } 
      );

      const setupIntent = await stripeInstance.setupIntents.create({
        customer: stripeCustomer.stripe_customer_id,
        payment_method_types: ['card'],
        usage: 'off_session', 
      });

      res.json({
        success: true,
        client_secret: setupIntent.client_secret,
        setup_intent_id: setupIntent.id,
        customer_id: stripeCustomer.stripe_customer_id,
        ephemeral_key: ephemeralKey.secret,            // 🌟 必须返回给前端
        currency: normalizedCurrency,
        publishable_key: config.publishableKey
      });

    } catch (error) {
      console.error('Error creating setup intent:', error);
      res.status(500).json({ success: false, error: 'Failed to create setup intent: ' + error.message });
    }
  });

  // Confirm setup intent
  app.post('/api/stripe/confirm-setup-intent', async (req, res) => {
    try {
      const { setup_intent_id, user_id, currency } = req.body;

      if (!setup_intent_id || !user_id || !currency) {
        return res.status(400).json({ success: false, error: 'Setup intent ID, user ID and currency are required' });
      }

      const normalizedCurrency = currency.toUpperCase();
      const { stripe: stripeInstance } = getStripeConfig(normalizedCurrency);
      const setupIntent = await stripeInstance.setupIntents.retrieve(setup_intent_id);

      if (setupIntent.status !== 'succeeded') {
        return res.status(400).json({ success: false, error: 'Setup intent not completed' });
      }

      const paymentMethodId = setupIntent.payment_method;
      const paymentMethod = await stripeInstance.paymentMethods.retrieve(paymentMethodId);

      await savePaymentMethodToDatabase(user_id, paymentMethod, normalizedCurrency, pool);

      res.json({
        success: true,
        message: 'Payment method added successfully',
        payment_method: {
          id: paymentMethod.id,
          type: paymentMethod.type,
          card: paymentMethod.card,
          created: paymentMethod.created,
          currency: normalizedCurrency
        }
      });

    } catch (error) {
      console.error('Error confirming setup intent:', error);
      res.status(500).json({ success: false, error: 'Failed to confirm setup intent: ' + error.message });
    }
  });

  // Get payment methods
  app.get('/api/stripe/payment-methods/:userId/:currency', async (req, res) => {
    try {
      const { userId, currency } = req.params;
      const normalizedCurrency = currency.toUpperCase();

      const [customerResults] = await pool.execute(
        'SELECT stripe_customer_id FROM stripe_customers WHERE user_id = ? AND currency = ?',
        [userId, normalizedCurrency]
      );

      if (customerResults.length === 0) {
        return res.json({ success: true, payment_methods: [] });
      }

      const customerId = customerResults[0].stripe_customer_id;
      const { stripe: stripeInstance } = getStripeConfig(normalizedCurrency);

      const paymentMethods = await stripeInstance.paymentMethods.list({
        customer: customerId,
        type: 'card',
      });

      res.json({
        success: true,
        payment_methods: paymentMethods.data.map(pm => ({
          id: pm.id,
          type: pm.type,
          card: pm.card,
          created: pm.created,
          currency: normalizedCurrency
        }))
      });

    } catch (error) {
      console.error('Error getting payment methods:', error);
      res.status(500).json({ success: false, error: 'Failed to get payment methods' });
    }
  });

  // Create payment intent
  app.post('/api/stripe/create-payment-intent', async (req, res) => {
    try {
      const { user_id, amount, currency, payment_method_id, metadata = {} } = req.body;

      if (!user_id || !amount || !currency || !payment_method_id) {
        return res.status(400).json({ success: false, error: 'Missing required parameters' });
      }

      const normalizedCurrency = currency.toUpperCase();
      const { stripe: stripeInstance } = getStripeConfig(normalizedCurrency);
      const stripeCustomer = await getOrCreateStripeCustomer(user_id, normalizedCurrency, pool);

      const paymentIntent = await stripeInstance.paymentIntents.create({
        amount: Math.round(amount * 100),
        currency: normalizedCurrency.toLowerCase(),
        customer: stripeCustomer.stripe_customer_id,
        payment_method: payment_method_id,
        confirmation_method: 'automatic',
        confirm: true,
        return_url: 'https://your-app.com/return',
        metadata: {
          user_id: user_id.toString(),
          currency: normalizedCurrency,
          amount: amount.toString(),
          app_version: '2.0.0',
          ...metadata
        }
      });

      console.log(`Payment intent created: ${paymentIntent.id}, Status: ${paymentIntent.status}`);

      if (paymentIntent.status === 'requires_action') {
        return res.json({
          success: true,
          requires_action: true,
          payment_intent_id: paymentIntent.id,
          client_secret: paymentIntent.client_secret
        });
      } else if (paymentIntent.status === 'succeeded') {

        return res.json({
          success: true,
          payment_intent_id: paymentIntent.id,
          status: 'succeeded',
          message: 'Payment processed and balance updated successfully'
        });
      } else {
        return res.status(400).json({
          success: false,
          error: `Payment failed with status: ${paymentIntent.status}`
        });
      }

    } catch (error) {
      console.error('Error creating payment intent:', error);
      res.status(500).json({ success: false, error: error.message || 'Failed to create payment intent' });
    }
  });

  console.log('✅ Multi-Account Stripe routes setup complete (MYR + USD)');
}

// Helper: Get or create Stripe customer
async function getOrCreateStripeCustomer(userId, currency, pool) {
  try {
    const [existingCustomer] = await pool.execute(
      'SELECT * FROM stripe_customers WHERE user_id = ? AND currency = ?',
      [userId, currency]
    );

    if (existingCustomer.length > 0) {
      return existingCustomer[0];
    }

    const [userResults] = await pool.execute(
      'SELECT email, username FROM users WHERE id = ?',
      [userId]
    );

    if (userResults.length === 0) throw new Error('User not found');

    const user = userResults[0];
    const { stripe: stripeInstance } = getStripeConfig(currency);

    const stripeCustomer = await stripeInstance.customers.create({
      email: user.email,
      name: user.username,
      metadata: { user_id: userId.toString(), currency }
    });

    await pool.execute(
      'INSERT INTO stripe_customers (user_id, stripe_customer_id, email, currency) VALUES (?, ?, ?, ?)',
      [userId, stripeCustomer.id, user.email, currency]
    );

    return {
      user_id: userId,
      stripe_customer_id: stripeCustomer.id,
      email: user.email,
      currency
    };

  } catch (error) {
    console.error('Error getting or creating Stripe customer:', error);
    throw error;
  }
}

// Helper: Save payment method to database
async function savePaymentMethodToDatabase(userId, paymentMethod, currency, pool) {
  try {
    const [existingMethods] = await pool.execute(
      'SELECT COUNT(*) as count FROM user_payment_methods WHERE user_id = ? AND currency = ? AND is_active = TRUE',
      [userId, currency]
    );

    const isDefault = existingMethods[0].count === 0;

    await pool.execute(`
      INSERT INTO user_payment_methods 
      (user_id, payment_method_id, payment_method_type, card_brand, card_last4, card_exp_month, card_exp_year, currency, is_default)
      VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)
    `, [
      userId,
      paymentMethod.id,
      paymentMethod.type,
      paymentMethod.card?.brand || null,
      paymentMethod.card?.last4 || null,
      paymentMethod.card?.exp_month || null,
      paymentMethod.card?.exp_year || null,
      currency,
      isDefault
    ]);

  } catch (error) {
    console.error('Error saving payment method to database:', error);
    throw error;
  }
}

// 🔧 FIXED: Handle payment succeeded - removed invalid stripe_charge_id column
async function handlePaymentSucceeded(paymentIntent, pool, currency) {
  try {
    console.log(`🎉 Processing successful payment: ${paymentIntent.id} for ${currency}`);

    const userId = paymentIntent.metadata?.user_id;
    const amount = parseFloat(paymentIntent.metadata?.amount || (paymentIntent.amount / 100));

    if (!userId) {
      console.error('Missing user_id metadata in payment intent');
      return;
    }

    // Prevent duplicate processing
    const [existingTransaction] = await pool.execute(`
      SELECT id FROM user_transactions 
      WHERE stripe_payment_intent_id = ? AND transaction_type = 'deposit'
      LIMIT 1
    `, [paymentIntent.id]);

    if (existingTransaction.length > 0) {
      console.log('⚠️ Payment already processed, skipping:', paymentIntent.id);
      return;
    }

    // Calculate net amount (after ~2.9% + 30¢ Stripe fee approximation)
    // Using amount directly from metadata for simplicity and accuracy
    const chargeAmount = amount;
    const netAmount = chargeAmount; // Credit full amount — Stripe fees handled separately

    console.log(`💰 Amount: ${chargeAmount} ${currency}, Crediting: ${netAmount} ${currency}`);

    const connection = await pool.getConnection();
    await connection.beginTransaction();

    try {
      // Double-check for duplicates inside transaction
      const [doubleCheck] = await connection.execute(`
        SELECT id FROM user_transactions 
        WHERE stripe_payment_intent_id = ? AND transaction_type = 'deposit'
        LIMIT 1
      `, [paymentIntent.id]);

      if (doubleCheck.length > 0) {
        await connection.rollback();
        console.log('⚠️ Payment already processed (double check), skipping');
        return;
      }

      // Check or create currency account
      const [existingAccount] = await connection.execute(`
        SELECT balance FROM user_currency_accounts 
        WHERE user_id = ? AND currency_code = ? AND is_active = TRUE
      `, [userId, currency]);

      let balanceBefore = 0;

      if (existingAccount.length > 0) {
        balanceBefore = parseFloat(existingAccount[0].balance);

        await connection.execute(`
          UPDATE user_currency_accounts 
          SET balance = balance + ?, updated_at = NOW()
          WHERE user_id = ? AND currency_code = ? AND is_active = TRUE
        `, [netAmount, userId, currency]);
      } else {
        console.log(`🆕 Creating new currency account for ${currency}`);

        await connection.execute(`
          INSERT INTO user_currency_accounts (user_id, currency_code, balance, is_active)
          VALUES (?, ?, ?, TRUE)
        `, [userId, currency, netAmount]);
      }

      const balanceAfter = balanceBefore + netAmount;

      // 🔧 FIXED: Only use columns that exist in user_transactions table
      await connection.execute(`
        INSERT INTO user_transactions 
        (user_id, currency_code, transaction_type, amount, balance_before, balance_after, description, stripe_payment_intent_id, payment_processor)
        VALUES (?, ?, 'deposit', ?, ?, ?, ?, ?, 'stripe')
      `, [
        userId,
        currency,
        netAmount,
        balanceBefore,
        balanceAfter,
        `Top Up via Stripe: ${chargeAmount} ${currency}`,
        paymentIntent.id
      ]);

      await connection.commit();

      console.log('✅ Payment processed successfully:');
      console.log(`  Amount: ${chargeAmount} ${currency}`);
      console.log(`  Balance: ${balanceBefore} → ${balanceAfter}`);

    } catch (error) {
      await connection.rollback();
      console.error('Error in transaction, rolling back:', error);
      throw error;
    } finally {
      connection.release();
    }

  } catch (error) {
    console.error('Error processing successful payment:', error);
  }
}

async function handlePaymentFailed(paymentIntent, pool, currency) {
  try {
    console.log(`❌ Processing failed payment: ${paymentIntent.id} for ${currency}`);
  } catch (error) {
    console.error('Error processing failed payment:', error);
  }
}

function getPublishableKeys() {
  return {
    MYR: STRIPE_ACCOUNTS.MYR.publishableKey,
    USD: STRIPE_ACCOUNTS.USD.publishableKey
  };
}

module.exports = { setupMultiAccountStripeRoutes, getPublishableKeys };