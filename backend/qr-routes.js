// qr-routes.js
const crypto = require('crypto');

// In-memory store for pay tokens
// token → { userId, expiresAt }
const payTokenStore = new Map();

// Clean up expired tokens every minute
setInterval(() => {
  const now = Date.now();
  for (const [token, data] of payTokenStore.entries()) {
    if (data.expiresAt < now) payTokenStore.delete(token);
  }
}, 60_000);

function setupQRRoutes(app) {

  // ── GENERATE PAY TOKEN (dynamic, 30s TTL) ──────────────────────────────────
  app.post('/api/qr/pay-token', async (req, res) => {
    const { userId } = req.body;
    if (!userId) return res.status(400).json({ error: 'userId required' });

    // Remove any previous token for this user
    for (const [t, d] of payTokenStore.entries()) {
      if (d.userId === parseInt(userId)) payTokenStore.delete(t);
    }

    const token = crypto.randomBytes(24).toString('hex');
    payTokenStore.set(token, {
      userId: parseInt(userId),
      expiresAt: Date.now() + 35_000, // 35s (5s grace)
    });

    res.json({ token });
  });

  // ── VALIDATE PAY TOKEN ──────────────────────────────────────────────────────
  app.post('/api/qr/validate-token', async (req, res) => {
    const { token } = req.body;
    const data = payTokenStore.get(token);

    if (!data || data.expiresAt < Date.now()) {
      return res.json({ valid: false, error: 'Token expired or invalid' });
    }

    res.json({ valid: true, userId: data.userId });
  });

  console.log('✅ QR routes setup complete');
}

module.exports = { setupQRRoutes };