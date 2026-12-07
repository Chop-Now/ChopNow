import api from './api';

const listingService = {
  // Get all listings (public with filters)
  // options: axios config passthrough e.g. { silent: true } to suppress error toasts
  getListings: async (filters = {}, options = {}) => {
    try {
      const params = new URLSearchParams();
      Object.entries(filters).forEach(([key, value]) => {
        if (value) params.append(key, value);
      });

      const response = await api.get(`/api/listings?${params.toString()}`, options);
      return response.data;
    } catch (error) {
      throw error.response?.data || error;
    }
  },

  // Count a search toward "Trending". The web shop filters in the browser, so
  // it never hits GET /api/listings?search=..., which is where the backend
  // records searches (services/searchTermService.js). Fire-and-forget.
  recordSearch: (term) => {
    const t = String(term || '').trim();
    if (t.length < 2) return;
    api
      .get(`/api/listings?search=${encodeURIComponent(t)}&limit=1`, { silent: true })
      .catch(() => {});
  },

  // Most-searched terms of the last week (public). Silent: the search popup
  // falls back to categories when this is empty or unavailable.
  getTrendingSearches: async (limit = 6) => {
    const response = await api.get(`/api/listings/trending?limit=${limit}`, { silent: true });
    return response.data?.terms || [];
  },

  // Get listings near a location, with real per-listing distance in km (public)
  getNearbyListings: async (lat, lng, filters = {}, options = {}) => {
    try {
      const params = new URLSearchParams({ lat, lng });
      Object.entries(filters).forEach(([key, value]) => {
        if (value) params.append(key, value);
      });

      const response = await api.get(`/api/listings/nearby?${params.toString()}`, options);
      return response.data;
    } catch (error) {
      throw error.response?.data || error;
    }
  },

  // Get listings by business (public)
  getListingsByBusiness: async (businessId, status, limit) => {
    try {
      const params = new URLSearchParams();
      if (status) params.append('status', status);
      if (limit) params.append('limit', limit);
      const query = params.toString() ? `?${params.toString()}` : '';
      const response = await api.get(`/api/listings/business/${businessId}${query}`);
      return response.data;
    } catch (error) {
      throw error.response?.data || error;
    }
  },

  // Get single listing
  getListingById: async (id) => {
    try {
      const response = await api.get(`/api/listings/${id}`);
      return response.data;
    } catch (error) {
      throw error.response?.data || error;
    }
  },

  // Create listing
  createListing: async (listingData) => {
    try {
      const response = await api.post('/api/listings', listingData);
      return response.data;
    } catch (error) {
      throw error.response?.data || error;
    }
  },

  // Update listing
  updateListing: async (id, updates) => {
    try {
      const response = await api.put(`/api/listings/${id}`, updates);
      return response.data;
    } catch (error) {
      throw error.response?.data || error;
    }
  },

  // Delete listing
  deleteListing: async (id) => {
    try {
      const response = await api.delete(`/api/listings/${id}`);
      return response.data;
    } catch (error) {
      throw error.response?.data || error;
    }
  },

  // Upload photos
  uploadPhotos: async (id, formData) => {
    try {
      const response = await api.post(`/api/listings/${id}/photos`, formData, {
        headers: {
          'Content-Type': 'multipart/form-data',
        },
      });
      return response.data;
    } catch (error) {
      throw error.response?.data || error;
    }
  },
};

export default listingService;
