import { useEffect, useState } from 'react';
import { favoriteService } from '../services';

/**
 * Which listings the signed-in buyer has saved, shared by every product card
 * (one GET /api/favorites?type=listing per visit, not one check per card).
 * Toggling updates every card at once.
 */
let saved = new Set();
let loadedFor = null; // the user id the set was loaded for
let loading = null;
const listeners = new Set();
const emit = () => listeners.forEach((fn) => fn(saved));

const load = (userId) => {
  if (loadedFor === userId || loading) return loading;
  loading = favoriteService
    .getFavorites('listing')
    .then((d) => {
      saved = new Set((d?.favorites || []).map((f) => f.listing?._id).filter(Boolean));
      loadedFor = userId;
      emit();
    })
    .catch(() => {})
    .finally(() => {
      loading = null;
    });
  return loading;
};

export default function useSavedDeals(userId) {
  const [ids, setIds] = useState(saved);

  useEffect(() => {
    listeners.add(setIds);
    if (userId) load(userId);
    else if (loadedFor) {
      // Signed out: forget the last account's saves.
      saved = new Set();
      loadedFor = null;
      emit();
    }
    return () => listeners.delete(setIds);
  }, [userId]);

  const toggle = async (listingId) => {
    const r = await favoriteService.toggleFavorite('listing', listingId);
    saved = new Set(saved);
    if (r.isFavorite) saved.add(listingId);
    else saved.delete(listingId);
    emit();
    return r.isFavorite;
  };

  return { isSaved: (id) => ids.has(id), toggle };
}
