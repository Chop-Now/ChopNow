import React, { useEffect, useMemo, useState } from 'react';
import { useNavigate } from 'react-router-dom';
import { Store, Zap } from 'lucide-react';
import { categories } from '../../assets/assets';
import { useAppContext } from '../../context/AppContext';
import listingService from '../../services/listingService';
import { optimizedImage } from '../../utils/imageUrl';

const TABS = [
  { key: 'all', label: 'All' },
  { key: 'deals', label: 'Deals' },
  { key: 'shops', label: 'Shops' },
];

/**
 * The popup under the shop search box. Empty box: trending searches (from
 * GET /api/listings/trending) or, while there are none, popular categories.
 * Typing: matching deals and shops from the listings already loaded, with
 * tabs to narrow to one kind.
 */
const SearchPanel = ({ query, onPick, onClose }) => {
  const navigate = useNavigate();
  const { products } = useAppContext();
  const [tab, setTab] = useState('all');
  const [trending, setTrending] = useState(null);

  useEffect(() => {
    let alive = true;
    listingService
      .getTrendingSearches()
      .then((terms) => alive && setTrending(terms))
      .catch(() => alive && setTrending([]));
    return () => {
      alive = false;
    };
  }, []);

  const q = query.trim().toLowerCase();
  const { deals, shops } = useMemo(() => {
    if (!q) return { deals: [], shops: [] };
    const live = (products || []).filter((p) => p?.inStock);
    const deals = live.filter((p) => p?.name?.toLowerCase().includes(q)).slice(0, 6);
    const seen = new Set();
    const shops = [];
    for (const p of live) {
      const name = p?.vendor;
      if (name && name.toLowerCase().includes(q) && !seen.has(name)) {
        seen.add(name);
        shops.push({ name, id: p.vendorId });
      }
    }
    return { deals, shops: shops.slice(0, 6) };
  }, [q, products]);

  const row =
    'flex w-full cursor-pointer items-center gap-3 border-b border-moringa/10 py-3 text-left text-sm text-char last:border-0 hover:text-moringa';
  const heading = 'mb-1 mt-4 text-xs font-medium text-moringa-muted first:mt-0';

  const openDeal = (p) => {
    onClose();
    navigate(`/shop/${p.category?.toLowerCase() || 'all'}/${p._id}`);
  };

  const showDeals = tab !== 'shops';
  const showShops = tab !== 'deals';
  const nothing = q && !(showDeals && deals.length) && !(showShops && shops.length);

  return (
    <div className="absolute left-0 right-0 top-full z-40 mt-2 overflow-hidden rounded-3xl border border-moringa/10 bg-surface shadow-xl">
      <div
        role="tablist"
        aria-label="Search in"
        className="flex gap-8 border-b border-moringa/10 px-6"
      >
        {TABS.map((t) => (
          <button
            key={t.key}
            type="button"
            role="tab"
            aria-selected={tab === t.key}
            onMouseDown={(e) => e.preventDefault()} // keep focus in the search box
            onClick={() => setTab(t.key)}
            className={`relative cursor-pointer py-4 text-sm font-semibold ${
              tab === t.key ? 'text-moringa' : 'text-char hover:text-moringa'
            }`}
          >
            {t.label}
            {tab === t.key && (
              <span className="absolute inset-x-0 bottom-0 h-1 rounded-t bg-moringa" />
            )}
          </button>
        ))}
      </div>

      <div className="max-h-[60vh] overflow-y-auto px-6 py-4">
        {!q && (
          <>
            <p className={heading}>{trending?.length ? 'Trending' : 'Popular categories'}</p>
            <ul>
              {trending?.length
                ? trending.map((t) => (
                    <li key={t.term || t}>
                      <button
                        type="button"
                        onMouseDown={(e) => e.preventDefault()}
                        onClick={() => onPick(t.term || t)}
                        className={row}
                      >
                        <Zap size={16} className="shrink-0 fill-moringa text-moringa" />
                        {t.term || t}
                      </button>
                    </li>
                  ))
                : categories.map((c) => (
                    <li key={c.path}>
                      <button
                        type="button"
                        onMouseDown={(e) => e.preventDefault()}
                        onClick={() => {
                          onClose();
                          navigate(`/shop/${c.path.toLowerCase()}`);
                        }}
                        className={row}
                      >
                        <Zap size={16} className="shrink-0 fill-moringa text-moringa" />
                        {c.text}
                      </button>
                    </li>
                  ))}
            </ul>
          </>
        )}

        {q && showDeals && deals.length > 0 && (
          <>
            <p className={heading}>Deals</p>
            <ul>
              {deals.map((p) => (
                <li key={p._id}>
                  <button
                    type="button"
                    onMouseDown={(e) => e.preventDefault()}
                    onClick={() => openDeal(p)}
                    className={row}
                  >
                    {p.image?.[0] ? (
                      <img
                        src={optimizedImage(p.image[0], 96)}
                        alt=""
                        className="h-9 w-9 shrink-0 rounded-lg object-cover"
                      />
                    ) : (
                      <span className="h-9 w-9 shrink-0 rounded-lg bg-moringa/5" />
                    )}
                    <span className="min-w-0 flex-1 truncate">{p.name}</span>
                    <span className="shrink-0 text-xs text-moringa-muted">
                      RWF {Number(p.offerPrice || 0).toLocaleString()}
                    </span>
                  </button>
                </li>
              ))}
            </ul>
          </>
        )}

        {q && showShops && shops.length > 0 && (
          <>
            <p className={heading}>Shops</p>
            <ul>
              {shops.map(({ name, id }) => (
                <li key={name}>
                  <button
                    type="button"
                    onMouseDown={(e) => e.preventDefault()}
                    onClick={() => {
                      // A shop opens its own page; without an id, filter the shop by its name.
                      if (id) {
                        onClose();
                        navigate(`/store/${id}`);
                      } else onPick(name);
                    }}
                    className={row}
                  >
                    <Store size={16} className="shrink-0 text-moringa" />
                    {name}
                  </button>
                </li>
              ))}
            </ul>
          </>
        )}

        {nothing && (
          <p className="py-3 text-sm text-moringa-muted">
            Nothing matches &ldquo;{query.trim()}&rdquo; yet.
          </p>
        )}
      </div>
    </div>
  );
};

export default SearchPanel;
