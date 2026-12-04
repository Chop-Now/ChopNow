import api from './api';

const reviewService = {
  // Get all reviews for a business
  getBusinessReviews: async (businessId, limit = 50) => {
    try {
      const response = await api.get(`/api/reviews/business/${businessId}?limit=${limit}`);
      return response.data;
    } catch (error) {
      throw error.response?.data || error;
    }
  },

  // Get a single review by ID
  getReviewById: async (id) => {
    try {
      const response = await api.get(`/api/reviews/${id}`);
      return response.data;
    } catch (error) {
      throw error.response?.data || error;
    }
  },

  // Create a new review (consumer only)
  createReview: async (reviewData) => {
    try {
      const response = await api.post('/api/reviews', reviewData);
      return response.data;
    } catch (error) {
      throw error.response?.data || error;
    }
  },

  // Get current user's reviews
  getMyReviews: async () => {
    try {
      const response = await api.get('/api/reviews/my/list');
      return response.data;
    } catch (error) {
      throw error.response?.data || error;
    }
  },

  // Update a review
  updateReview: async (id, reviewData) => {
    try {
      const response = await api.put(`/api/reviews/${id}`, reviewData);
      return response.data;
    } catch (error) {
      throw error.response?.data || error;
    }
  },

  // Delete a review
  deleteReview: async (id) => {
    try {
      const response = await api.delete(`/api/reviews/${id}`);
      return response.data;
    } catch (error) {
      throw error.response?.data || error;
    }
  },

  // Add business owner response to a review
  addBusinessResponse: async (reviewId, responseText) => {
    try {
      const response = await api.post(`/api/reviews/${reviewId}/response`, {
        response: responseText,
      });
      return response.data;
    } catch (error) {
      throw error.response?.data || error;
    }
  },

  // ---- Admin moderation ----

  // Every review on the platform. params: status, rating ('low' or 1-5), business, q, replied, page, limit
  getAdminReviews: async (params = {}) => {
    try {
      const clean = Object.fromEntries(
        Object.entries(params).filter(([, v]) => v !== '' && v != null)
      );
      const response = await api.get('/api/reviews/admin/list', { params: clean });
      return response.data;
    } catch (error) {
      throw error.response?.data || error;
    }
  },

  // Hide a review from the public and from the shop's rating, or restore it.
  moderateReview: async (id, status, reason) => {
    try {
      const response = await api.patch(`/api/reviews/${id}/moderate`, { status, reason });
      return response.data;
    } catch (error) {
      throw error.response?.data || error;
    }
  },
};

export default reviewService;
