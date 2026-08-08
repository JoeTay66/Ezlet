function setupContactsRoutes(app, pool) {

    // ── Ensure table exists (migration-safe) ────────────────────────────────
    async function ensureContactsTable() {
      await pool.execute(`
        CREATE TABLE IF NOT EXISTS user_contacts (
          id            INT AUTO_INCREMENT PRIMARY KEY,
          owner_id      INT NOT NULL,
          contact_id    INT NOT NULL,
          nickname      VARCHAR(80) DEFAULT NULL,
          created_at    TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
          UNIQUE KEY uq_owner_contact (owner_id, contact_id),
          FOREIGN KEY (owner_id)   REFERENCES users(id) ON DELETE CASCADE,
          FOREIGN KEY (contact_id) REFERENCES users(id) ON DELETE CASCADE,
          INDEX idx_owner_id   (owner_id),
          INDEX idx_contact_id (contact_id)
        )
      `);
    }
    ensureContactsTable().catch(e =>
      console.error('⚠️  user_contacts table init error:', e.message)
    );
  
    // ── GET /api/contacts/:userId  ── list all contacts A-Z ─────────────────
    app.get('/api/contacts/:userId', async (req, res) => {
      try {
        const { userId } = req.params;
        const [rows] = await pool.execute(
          `SELECT uc.id AS contact_row_id,
                  uc.nickname,
                  uc.created_at AS added_at,
                  u.id, u.username, u.email, u.phone_number, u.country
           FROM   user_contacts uc
           JOIN   users u ON u.id = uc.contact_id
           WHERE  uc.owner_id = ?
           ORDER  BY u.username ASC`,
          [userId]
        );
        res.json({ contacts: rows });
      } catch (e) {
        console.error('Get contacts error:', e);
        res.status(500).json({ error: e.message });
      }
    });
  
    // ── POST /api/contacts/:userId/add  ── add a contact ────────────────────
    app.post('/api/contacts/:userId/add', async (req, res) => {
      try {
        const { userId } = req.params;
        const { contactId, nickname } = req.body;
  
        if (!contactId) return res.status(400).json({ error: 'contactId required' });
        if (Number(userId) === Number(contactId))
          return res.status(400).json({ error: 'Cannot add yourself' });
  
        // Verify the target user exists
        const [users] = await pool.execute(
          'SELECT id, username, email, phone_number, country FROM users WHERE id = ?',
          [contactId]
        );
        if (users.length === 0) return res.status(404).json({ error: 'User not found' });
  
        await pool.execute(
          `INSERT INTO user_contacts (owner_id, contact_id, nickname)
           VALUES (?, ?, ?)
           ON DUPLICATE KEY UPDATE nickname = VALUES(nickname)`,
          [userId, contactId, nickname || null]
        );
  
        res.json({ message: 'Contact added', user: users[0] });
      } catch (e) {
        console.error('Add contact error:', e);
        res.status(500).json({ error: e.message });
      }
    });
  
    // ── DELETE /api/contacts/:userId/remove/:contactId ── remove contact ────
    app.delete('/api/contacts/:userId/remove/:contactId', async (req, res) => {
      try {
        const { userId, contactId } = req.params;
        await pool.execute(
          'DELETE FROM user_contacts WHERE owner_id = ? AND contact_id = ?',
          [userId, contactId]
        );
        res.json({ message: 'Contact removed' });
      } catch (e) {
        console.error('Remove contact error:', e);
        res.status(500).json({ error: e.message });
      }
    });
  
    // ── PATCH /api/contacts/:userId/nickname/:contactId ── update nickname ──
    app.patch('/api/contacts/:userId/nickname/:contactId', async (req, res) => {
      try {
        const { userId, contactId } = req.params;
        const { nickname } = req.body;
        await pool.execute(
          'UPDATE user_contacts SET nickname = ? WHERE owner_id = ? AND contact_id = ?',
          [nickname || null, userId, contactId]
        );
        res.json({ message: 'Nickname updated' });
      } catch (e) {
        console.error('Update nickname error:', e);
        res.status(500).json({ error: e.message });
      }
    });
  
    // ── GET /api/contacts/:userId/recent  ── recent transfer recipients ─────
    // Returns the last N distinct users this user has sent money to
    app.get('/api/contacts/:userId/recent', async (req, res) => {
      try {
        const { userId } = req.params;
        const limit = Math.min(parseInt(req.query.limit) || 10, 20);
  
        const [rows] = await pool.execute(
          `SELECT   u.id, u.username, u.email, u.phone_number, u.country,
                    MAX(t.created_at) AS last_transfer_at
           FROM     user_transfers t
           JOIN     users u ON u.id = t.to_user_id
           WHERE    t.from_user_id = ?
             AND    t.status = 'completed'
           GROUP BY u.id, u.username, u.email, u.phone_number, u.country
           ORDER BY last_transfer_at DESC
           LIMIT    ?`,
          [userId, limit]
        );
        res.json({ recent: rows });
      } catch (e) {
        console.error('Recent transfers error:', e);
        res.status(500).json({ error: e.message });
      }
    });
  
    // ── GET /api/contacts/:userId/check/:contactId ── is-contact check ──────
    app.get('/api/contacts/:userId/check/:contactId', async (req, res) => {
      try {
        const { userId, contactId } = req.params;
        const [rows] = await pool.execute(
          'SELECT id, nickname FROM user_contacts WHERE owner_id = ? AND contact_id = ?',
          [userId, contactId]
        );
        res.json({ isContact: rows.length > 0, nickname: rows[0]?.nickname ?? null });
      } catch (e) {
        console.error('Check contact error:', e);
        res.status(500).json({ error: e.message });
      }
    });
  }
  
  module.exports = { setupContactsRoutes };