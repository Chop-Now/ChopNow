import api from './api';

// Tells the header's unread dot to refresh after something was read or deleted
export const NOTIFICATIONS_CHANGED = 'chopnow:notifications-changed';
const announceChange = () => window.dispatchEvent(new Event(NOTIFICATIONS_CHANGED));

const notificationService = {
  // Get all notifications
  getNotifications: async (filters = {}) => {
    try {
      const params = new URLSearchParams(filters);
      const response = await api.get(`/api/notifications?${params.toString()}`);
      return response.data;
    } catch (error) {
      throw error.response?.data || error;
    }
  },

  // Get notification by ID with full details
  getNotificationById: async (id) => {
    try {
      const response = await api.get(`/api/notifications/${id}`);
      return response.data;
    } catch (error) {
      throw error.response?.data || error;
    }
  },

  // Mark a single notification as read
  markAsRead: async (id) => {
    try {
      const response = await api.put(`/api/notifications/${id}/read`);
      announceChange();
      return response.data;
    } catch (error) {
      throw error.response?.data || error;
    }
  },

  // Mark all notifications as read
  markAllAsRead: async () => {
    try {
      const response = await api.put('/api/notifications/read-all');
      announceChange();
      return response.data;
    } catch (error) {
      throw error.response?.data || error;
    }
  },

  // Delete a notification
  deleteNotification: async (id) => {
    try {
      const response = await api.delete(`/api/notifications/${id}`);
      announceChange();
      return response.data;
    } catch (error) {
      throw error.response?.data || error;
    }
  },

  // Get unread count
  getUnreadCount: async () => {
    try {
      // silent: polled in the background by the header, so never pop error toasts
      const response = await api.get('/api/notifications/unread/count', { silent: true });
      return response.data;
    } catch (error) {
      throw error.response?.data || error;
    }
  },
};

export default notificationService;
