// The application screen tells a shop "we will notify you in the app once reviewed". This checks
// that a review decision really leaves a notification for the owner, and that a failure to
// notify never breaks the decision. No database needed: the Notification model is replaced.
jest.mock('../models/Notification', () => ({ createNotification: jest.fn() }));
jest.mock('../utils/logger', () => ({
  info: jest.fn(),
  warn: jest.fn(),
  error: jest.fn(),
  debug: jest.fn(),
}));

const Notification = require('../models/Notification');
const logger = require('../utils/logger');
const { notifyShopOwner } = require('../controllers/businessController');

describe('notifyShopOwner', () => {
  beforeEach(() => jest.clearAllMocks());

  it('creates a system notification for the owner, linked to the shop', async () => {
    await notifyShopOwner(
      { _id: 'biz1', name: 'QA Test Bakery', owner: { _id: 'user1' } },
      { title: 'You are approved!', message: 'live', link: '/business/dashboard' }
    );
    expect(Notification.createNotification).toHaveBeenCalledWith({
      user: 'user1',
      title: 'You are approved!',
      message: 'live',
      type: 'system',
      relatedBusiness: 'biz1',
      link: '/business/dashboard',
    });
  });

  it('accepts an owner that is a plain id (not populated)', async () => {
    await notifyShopOwner(
      { _id: 'biz1', owner: 'user2' },
      { title: 't', message: 'm', link: '/x' }
    );
    expect(Notification.createNotification.mock.calls[0][0].user).toBe('user2');
  });

  it('does nothing when the shop has no owner', async () => {
    await notifyShopOwner({ _id: 'biz1' }, { title: 't', message: 'm', link: '/x' });
    expect(Notification.createNotification).not.toHaveBeenCalled();
  });

  it('never throws when the notification cannot be saved', async () => {
    Notification.createNotification.mockRejectedValueOnce(new Error('db down'));
    await expect(
      notifyShopOwner({ _id: 'biz1', owner: 'u' }, { title: 't', message: 'm', link: '/x' })
    ).resolves.toBeUndefined();
    expect(logger.error).toHaveBeenCalled();
  });
});
