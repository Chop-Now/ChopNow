/** What a customer reads when pawaPay refuses to start a payment (pure, no database). */
const { initiationRejectionMessage } = require('../utils/paymentMessages');

describe('initiationRejectionMessage', () => {
  const tooSmall = {
    failureCode: 'AMOUNT_OUT_OF_BOUNDS',
    failureMessage:
      "The amount needs to be more than '100' and less than '1500000' for provider 'AIRTEL_RWA'.",
  };

  it('says Airtel needs more than RWF 100 and that nothing was taken', () => {
    const m = initiationRejectionMessage(tooSmall, 'AIRTEL_RWA');
    expect(m).toContain('Airtel Money needs an order of more than RWF 100');
    expect(m).toContain('No money was taken');
  });

  it('names MTN when the network is MTN', () => {
    expect(initiationRejectionMessage(tooSmall, 'MTN_MOMO_RWA')).toContain('MTN Mobile Money');
  });

  it('still answers when the bounds cannot be read', () => {
    const m = initiationRejectionMessage({ failureCode: 'AMOUNT_OUT_OF_BOUNDS' }, 'AIRTEL_RWA');
    expect(m).toContain('cannot take this amount');
  });

  it('explains an unregistered number', () => {
    expect(initiationRejectionMessage({ failureCode: 'PAYER_NOT_FOUND' }, 'AIRTEL_RWA')).toContain(
      'not registered for Airtel Money'
    );
  });

  it('keeps the old wording for a code it does not know, or none at all', () => {
    expect(initiationRejectionMessage({ failureCode: 'SOMETHING_NEW' }, 'AIRTEL_RWA')).toBe(
      'Payment initiation rejected by pawaPay'
    );
    expect(initiationRejectionMessage(undefined, 'AIRTEL_RWA')).toBe(
      'Payment initiation rejected by pawaPay'
    );
  });
});
