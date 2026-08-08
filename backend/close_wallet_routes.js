// ─────────────────────────────────────────────────────────────────────────────
// ADD THESE ROUTES to your shared-wallet-routes.js
// inside the setupSharedWalletRoutes(app, pool) function
// ─────────────────────────────────────────────────────────────────────────────

// ── INITIATE CLOSE REQUEST ────────────────────────────────────────────────────
// Owner calls this. Creates a close_request row + one vote row per active member.
app.post('/api/shared-wallets/:walletId/close-request', async (req, res) => {
  const { walletId } = req.params;
  const { userId, distributionMode, distribution } = req.body;

  const conn = await pool.getConnection();
  try {
    const [ownership] = await conn.query(
      `SELECT * FROM shared_wallet_members
       WHERE wallet_id = ? AND user_id = ? AND role = 'owner' AND status = 'active'`,
      [walletId, userId]
    );
    if (!ownership.length) {
      conn.release();
      return res.status(403).json({ error: 'Only the owner can initiate close' });
    }

    const [wallets] = await conn.query(
      `SELECT * FROM shared_wallets WHERE wallet_id = ? AND status IN ('active', 'closing')`,
      [walletId]
    );
    if (!wallets.length) {
      conn.release();
      return res.status(404).json({ error: 'Wallet not found or already closed' });
    }

    await conn.beginTransaction();

    // Cancel any existing pending close request
    await conn.query(
      `UPDATE shared_wallet_close_requests SET status = 'cancelled'
       WHERE wallet_id = ? AND status = 'pending'`,
      [walletId]
    );

    const [result] = await conn.query(
      `INSERT INTO shared_wallet_close_requests
         (wallet_id, initiated_by, distribution_mode, distribution_json, status)
       VALUES (?, ?, ?, ?, 'pending')`,
      [walletId, userId, distributionMode, JSON.stringify(distribution)]
    );
    const requestId = result.insertId;

    const [members] = await conn.query(
      `SELECT user_id FROM shared_wallet_members
       WHERE wallet_id = ? AND status = 'active'`,
      [walletId]
    );

    for (const m of members) {
      const isOwner = m.user_id === userId;
      await conn.query(
        `INSERT INTO shared_wallet_close_votes (request_id, user_id, vote)
         VALUES (?, ?, ?)`,
        [requestId, m.user_id, isOwner ? 'approve' : null]
      );
    }

    await conn.query(
      `UPDATE shared_wallets SET status = 'closing' WHERE wallet_id = ?`,
      [walletId]
    );

    await conn.commit();
    res.json({ success: true, requestId });
  } catch (err) {
    await conn.rollback();
    console.error('Close request error:', err);
    res.status(500).json({ error: 'Failed to initiate close request' });
  } finally {
    conn.release();
  }
});

// ── GET CLOSE REQUEST STATUS ──────────────────────────────────────────────────
app.get('/api/shared-wallets/:walletId/close-request', async (req, res) => {
  const { walletId } = req.params;
  const { userId } = req.query;

  try {
    const [requests] = await pool.query(
      `SELECT cr.*, u.username AS initiated_by_username
       FROM shared_wallet_close_requests cr
       JOIN users u ON cr.initiated_by = u.id
       WHERE cr.wallet_id = ? AND cr.status IN ('pending', 'rejected')
       ORDER BY cr.created_at DESC LIMIT 1`,
      [walletId]
    );
    if (!requests.length) {
      return res.json({ hasRequest: false });
    }

    const req_row = requests[0];

    const [votes] = await pool.query(
      `SELECT cv.*, u.username
       FROM shared_wallet_close_votes cv
       JOIN users u ON cv.user_id = u.id
       WHERE cv.request_id = ?`,
      [req_row.id]
    );

    const distribution = JSON.parse(req_row.distribution_json);
    const myVote = votes.find(v => v.user_id == userId)?.vote ?? null;

    res.json({
      hasRequest: true,
      requestStatus: req_row.status,  // 'pending' or 'rejected'
      requestId: req_row.id,
      initiatedBy: req_row.initiated_by,
      initiatedByUsername: req_row.initiated_by_username,
      distributionMode: req_row.distribution_mode,
      distribution,
      votes: votes.map(v => ({
        userId: v.user_id,
        username: v.username,
        vote: v.vote,
        rejectReason: v.reject_reason ?? null,
        rejectMode: v.reject_mode ?? null,
      })),
      myVote,
      totalVotes: votes.length,
      approvedCount: votes.filter(v => v.vote === 'approve').length,
      rejectedCount: votes.filter(v => v.vote === 'reject').length,
      pendingCount: votes.filter(v => v.vote === null).length,
    });
  } catch (err) {
    console.error('Get close request error:', err);
    res.status(500).json({ error: 'Failed to get close request' });
  }
});

// ── VOTE ON CLOSE REQUEST ─────────────────────────────────────────────────
app.post('/api/shared-wallets/:walletId/close-vote', async (req, res) => {
  const { walletId } = req.params;
  const { userId, approve, rejectReason, rejectMode } = req.body;

  const conn = await pool.getConnection();
  try {
    await conn.beginTransaction();

    // *** FIX: allow voting even if request is already 'rejected' by someone else
    //     (other members should still be able to cast their vote) ***
    const [requests] = await conn.query(
      `SELECT * FROM shared_wallet_close_requests
       WHERE wallet_id = ? AND status IN ('pending', 'rejected')
       ORDER BY created_at DESC LIMIT 1`,
      [walletId]
    );
    if (!requests.length) {
      await conn.rollback();
      conn.release();
      return res.status(404).json({ error: 'No active close request' });
    }
    const closeReq = requests[0];

    const voteValue = approve ? 'approve' : 'reject';
    await conn.query(
      `UPDATE shared_wallet_close_votes
       SET vote = ?, voted_at = NOW(), reject_reason = ?, reject_mode = ?
       WHERE request_id = ? AND user_id = ?`,
      [voteValue, rejectReason ?? null, rejectMode ?? null, closeReq.id, userId]
    );

    // ── Check votes after recording this vote ─────────────────────────────
    const [votes] = await conn.query(
      `SELECT vote FROM shared_wallet_close_votes WHERE request_id = ?`,
      [closeReq.id]
    );

    const pendingVotes = votes.filter(v => v.vote === null).length;
    const hasRejection = votes.some(v => v.vote === 'reject');
    const allApproved = votes.every(v => v.vote === 'approve');

    // Still waiting for more votes — keep status as-is, just return
    if (pendingVotes > 0) {
      // If someone just rejected but others haven't voted, keep 'pending'
      // so others can still vote
      if (closeReq.status === 'pending') {
        // leave as pending — no status change yet
      }
      await conn.commit();
      conn.release();
      return res.json({ success: true, action: 'voted', walletClosed: false });
    }

    // ── Everyone has voted now ────────────────────────────────────────────
    if (hasRejection) {
      // At least one rejection — mark rejected, wallet stays 'closing'
      await conn.query(
        `UPDATE shared_wallet_close_requests SET status = 'rejected' WHERE id = ?`,
        [closeReq.id]
      );
      await conn.commit();
      conn.release();
      return res.json({ success: true, action: 'rejected', walletClosed: false });
    }

    // ── Everyone approved → execute distribution & close ──────────────────
    const distribution = JSON.parse(closeReq.distribution_json);
    const [wallets] = await conn.query(
      `SELECT * FROM shared_wallets WHERE wallet_id = ?`, [walletId]
    );
    const wallet = wallets[0];
    const currency = wallet.currency_code;

    for (const [recipientId, amount] of Object.entries(distribution)) {
      const amt = parseFloat(amount);
      if (amt <= 0) continue;

      const [accounts] = await conn.query(
        `SELECT * FROM user_currency_accounts
         WHERE user_id = ? AND currency_code = ? AND is_active = 1`,
        [recipientId, currency]
      );

      if (accounts.length) {
        const balBefore = parseFloat(accounts[0].balance);
        const balAfter = balBefore + amt;
        await conn.query(
          `UPDATE user_currency_accounts SET balance = balance + ?
           WHERE user_id = ? AND currency_code = ?`,
          [amt, recipientId, currency]
        );
        await conn.query(
          `INSERT INTO user_transactions
             (user_id, transaction_type, amount, currency_code,
              description, balance_before, balance_after)
           VALUES (?, 'transfer_in', ?, ?, ?, ?, ?)`,
          [recipientId, amt, currency,
            `Received from ${wallet.name} | Close Wallet`,
            balBefore, balAfter]
        );
      } else {
        await conn.query(
          `INSERT INTO user_currency_accounts
             (user_id, currency_code, balance, is_active)
           VALUES (?, ?, ?, 1)
           ON DUPLICATE KEY UPDATE balance = balance + ?`,
          [recipientId, currency, amt, amt]
        );
        const [newAcc] = await conn.query(
          `SELECT balance FROM user_currency_accounts
           WHERE user_id = ? AND currency_code = ?`,
          [recipientId, currency]
        );
        const balAfterNew = parseFloat(newAcc[0].balance);
        await conn.query(
          `INSERT INTO user_transactions
             (user_id, transaction_type, amount, currency_code,
              description, balance_before, balance_after)
           VALUES (?, 'transfer_in', ?, ?, ?, ?, ?)`,
          [recipientId, amt, currency,
            `Received from ${wallet.name} | Close Wallet`,
            balAfterNew - amt, balAfterNew]
        );
      }
    }

    await conn.query(
      `UPDATE shared_wallets SET status = 'closed', balance = 0 WHERE wallet_id = ?`,
      [walletId]
    );
    await conn.query(
      `UPDATE shared_wallet_close_requests SET status = 'completed' WHERE id = ?`,
      [closeReq.id]
    );
    await conn.query(
      `INSERT INTO shared_wallet_transactions
         (wallet_id, user_id, type, amount, description, reference_id)
       VALUES (?, ?, 'expense', ?, 'Wallet closed - balance distributed', ?)`,
      [walletId, userId, wallet.balance, `SWC-${Date.now()}`]
    );

    await conn.commit();
    res.json({ success: true, action: 'approved', walletClosed: true });
  } catch (err) {
    await conn.rollback();
    console.error('Vote close error:', err);
    res.status(500).json({ error: 'Failed to process vote' });
  } finally {
    conn.release();
  }
});

// ── SMART REFUND PREVIEW ──────────────────────────────────────────────────────
// Calculates each member's net contribution (topup - expense)
// and returns a fair refund amount capped to available balance
app.get('/api/shared-wallets/:walletId/smart-refund', async (req, res) => {
  const { walletId } = req.params;
  const { userId } = req.query;

  try {
    // Auth check
    const [membership] = await pool.query(
      `SELECT * FROM shared_wallet_members
         WHERE wallet_id = ? AND user_id = ? AND status = 'active'`,
      [walletId, userId]
    );
    if (!membership.length) {
      return res.status(403).json({ error: 'Not a member' });
    }

    const [wallets] = await pool.query(
      `SELECT balance FROM shared_wallets WHERE wallet_id = ?`, [walletId]
    );
    const totalBalance = parseFloat(wallets[0].balance);

    // Sum topups per member
    const [topups] = await pool.query(
      `SELECT user_id, COALESCE(SUM(amount), 0) AS total
         FROM shared_wallet_transactions
         WHERE wallet_id = ? AND type = 'topup'
         GROUP BY user_id`,
      [walletId]
    );

    // Sum expenses per member
    const [expenses] = await pool.query(
      `SELECT user_id, COALESCE(SUM(amount), 0) AS total
         FROM shared_wallet_transactions
         WHERE wallet_id = ? AND type = 'expense'
         GROUP BY user_id`,
      [walletId]
    );

    // Get active members
    const [members] = await pool.query(
      `SELECT swm.user_id, u.username
         FROM shared_wallet_members swm
         JOIN users u ON swm.user_id = u.id
         WHERE swm.wallet_id = ? AND swm.status = 'active'`,
      [walletId]
    );

    const topupMap = Object.fromEntries(topups.map(t => [t.user_id, parseFloat(t.total)]));
    const expenseMap = Object.fromEntries(expenses.map(e => [e.user_id, parseFloat(e.total)]));

    // Net contribution for each member
    let netMap = {};
    for (const m of members) {
      const uid = m.user_id;
      netMap[uid] = (topupMap[uid] || 0) - (expenseMap[uid] || 0);
    }

    // Only distribute to those with positive net (they contributed more than spent)
    const positiveTotal = Object.values(netMap).reduce((s, v) => s + Math.max(0, v), 0);

    let result = members.map(m => {
      const uid = m.user_id;
      const net = netMap[uid] || 0;
      let refund = 0;
      if (positiveTotal > 0 && net > 0) {
        // Pro-rata from available balance
        refund = (net / positiveTotal) * totalBalance;
      }
      return {
        user_id: uid,
        username: m.username,
        total_topup: topupMap[uid] || 0,
        total_expense: expenseMap[uid] || 0,
        net_contribution: net,
        refund: Math.round(refund * 100) / 100,
      };
    });

    // Floating point rounding correction – assign remainder to top contributor
    const totalRefund = result.reduce((s, r) => s + r.refund, 0);
    const diff = Math.round((totalBalance - totalRefund) * 100) / 100;
    if (diff !== 0 && result.length > 0) {
      const topContrib = result.reduce((a, b) =>
        a.net_contribution > b.net_contribution ? a : b
      );
      topContrib.refund = Math.round((topContrib.refund + diff) * 100) / 100;
    }

    res.json(result);
  } catch (err) {
    console.error('Smart refund error:', err);
    res.status(500).json({ error: 'Failed to calculate smart refund' });
  }
});

// ── CANCEL CLOSE REQUEST (owner only) ────────────────────────────────────────
app.post('/api/shared-wallets/:walletId/close-cancel', async (req, res) => {
  const { walletId } = req.params;
  const { userId } = req.body;

  const conn = await pool.getConnection();
  try {
    await conn.beginTransaction();

    const [ownership] = await conn.query(
      `SELECT * FROM shared_wallet_members
       WHERE wallet_id = ? AND user_id = ? AND role = 'owner'`,
      [walletId, userId]
    );
    if (!ownership.length) {
      await conn.rollback();
      conn.release();
      return res.status(403).json({ error: 'Only owner can cancel' });
    }

    await conn.query(
      `UPDATE shared_wallet_close_requests
       SET status = 'cancelled'
       WHERE wallet_id = ? AND status IN ('pending', 'rejected')`,
      [walletId]
    );
    await conn.query(
      `UPDATE shared_wallets SET status = 'active' WHERE wallet_id = ?`,
      [walletId]
    );

    await conn.commit();
    res.json({ success: true });
  } catch (err) {
    await conn.rollback();
    console.error('Cancel close error:', err);
    res.status(500).json({ error: 'Failed to cancel close request' });
  } finally {
    conn.release();
  }
});
