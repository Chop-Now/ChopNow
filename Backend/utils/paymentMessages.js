// What a customer reads when pawaPay refuses to start a payment. Nothing was charged in any of
// these cases. Unknown codes keep the old wording so a new pawaPay code is never hidden.
const initiationRejectionMessage = (failureReason, correspondent) => {
  const network = correspondent === 'AIRTEL_RWA' ? 'Airtel Money' : 'MTN Mobile Money';
  switch (failureReason?.failureCode) {
    case 'AMOUNT_OUT_OF_BOUNDS': {
      const bounds = String(failureReason.failureMessage || '').match(/more than '(\d+)'/);
      return bounds
        ? `${network} needs an order of more than RWF ${Number(bounds[1]).toLocaleString('en-US')}. No money was taken. Pay with the other network or add more items.`
        : `${network} cannot take this amount. No money was taken. Try the other network.`;
    }
    case 'PAYER_NOT_FOUND':
    case 'INVALID_PAYER':
      return `That number is not registered for ${network}. Check it and try again.`;
    case 'PAYMENT_NOT_APPROVED':
    case 'INSUFFICIENT_BALANCE':
      return `${network} did not approve the payment. No money was taken.`;
    default:
      return 'Payment initiation rejected by pawaPay';
  }
};

module.exports = { initiationRejectionMessage };
