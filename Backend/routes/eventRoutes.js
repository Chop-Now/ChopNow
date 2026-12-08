const express = require('express');
const { recordEvent } = require('../controllers/visitController');

const router = express.Router();

// Website analytics: page views, add-to-cart and checkout events (anonymous, no sign-in).
router.post('/', recordEvent);

module.exports = router;
