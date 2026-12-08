import React, { useState, useEffect } from 'react';
import { ChevronDown } from 'lucide-react';
import { analyticsService } from '../services';
import { useAppContext } from '../context/AppContext';
import { formatImpactKg } from '../utils/impact';

const ShopSidebar = ({ sortBy, setSortBy, priceRange, setPriceRange }) => {
  const [showSortDropdown, setShowSortDropdown] = useState(false);
  const { isAuthenticated } = useAppContext();
  const [co2Saved, setCo2Saved] = useState(null);

  useEffect(() => {
    if (!isAuthenticated) return;
    let isMounted = true;
    analyticsService
      .getMyImpact()
      .then((data) => {
        if (isMounted) setCo2Saved(data.co2Saved || 0);
      })
      .catch(() => {
        if (isMounted) setCo2Saved(null);
      });
    return () => {
      isMounted = false;
    };
  }, [isAuthenticated]);

  const sortOptions = [
    'Distance (Nearest First)',
    'Price: Low to High',
    'Price: High to Low',
    'Date Posted',
    'A to Z',
    'Vendor Rating',
  ];

  return (
    <div
      className="flex h-full w-full flex-col rounded-3xl p-5"
      style={{
        backgroundColor: 'white',
        border: '1px solid #E3EBE6',
      }}
    >
      {/* Sort By Section */}
      <div className="mb-6">
        <label className="mb-2 block font-mono text-xs font-medium uppercase tracking-[0.14em] text-moringa-muted">
          Sort By
        </label>
        <div className="relative">
          <button
            onClick={() => setShowSortDropdown(!showSortDropdown)}
            className="flex w-full items-center rounded-xl bg-white px-3 py-2.5 justify-between text-xs transition-all hover:border-opacity-70"
            style={{
              border: '1px solid var(--color-surface-border)',
              color: 'var(--color-textColor)',
            }}
          >
            <span>{sortBy}</span>
            <ChevronDown
              className={`w-4 h-4 transition-transform ${showSortDropdown ? 'rotate-180' : ''}`}
              style={{ color: 'var(--color-moringa-muted)' }}
            />
          </button>

          {showSortDropdown && (
            <div
              className="absolute top-full left-0 right-0 mt-2 rounded-lg shadow-lg py-2 z-50"
              style={{
                backgroundColor: 'white',
                border: '1px solid #E3EBE6',
              }}
            >
              {sortOptions.map((option, index) => (
                <button
                  key={index}
                  onClick={() => {
                    setSortBy(option);
                    setShowSortDropdown(false);
                  }}
                  className="w-full px-3 py-2 text-left text-xs hover:bg-gray-50 transition-colors"
                  style={{
                    color: sortBy === option ? 'var(--color-solid)' : 'var(--color-textColor)',
                    fontWeight: sortBy === option ? '600' : '400',
                  }}
                >
                  {option}
                </button>
              ))}
            </div>
          )}
        </div>
      </div>

      {/* Price Range Section */}
      <div className="flex-1">
        <label className="mb-2 block font-mono text-xs font-medium uppercase tracking-[0.14em] text-moringa-muted">
          Price Range
        </label>

        <div className="mb-4">
          <input
            id="price-range"
            type="range"
            min="0"
            max="100000"
            step="1000"
            value={priceRange}
            onChange={(e) => setPriceRange(Number(e.target.value))}
            className="w-full h-2 rounded-full appearance-none cursor-pointer"
            style={{
              background: `linear-gradient(to right, var(--color-solid) 0%, var(--color-solid) ${(priceRange / 100000) * 100}%, #E3EBE6 ${(priceRange / 100000) * 100}%, #E3EBE6 100%)`,
            }}
          />
          <style>{`
            input[type="range"]::-webkit-slider-thumb {
              appearance: none;
              width: 18px;
              height: 18px;
              border-radius: 50%;
              background: var(--color-solid);
              cursor: pointer;
              border: 3px solid white;
              box-shadow: 0 2px 4px rgba(0, 0, 0, 0.1);
            }

            input[type="range"]::-moz-range-thumb {
              width: 18px;
              height: 18px;
              border-radius: 50%;
              background: var(--color-solid);
              cursor: pointer;
              border: 3px solid white;
              box-shadow: 0 2px 4px rgba(0, 0, 0, 0.1);
            }
          `}</style>
        </div>

        <div className="flex items-center justify-between text-xs">
          <span className="font-medium" style={{ color: 'var(--color-textColor)' }}>
            RWF 0
          </span>
          <span className="font-semibold" style={{ color: 'var(--color-solid)' }}>
            RWF {priceRange.toLocaleString()}
          </span>
          <span className="font-medium" style={{ color: 'var(--color-textColor)' }}>
            RWF 100,000
          </span>
        </div>
      </div>

      {/* Your Impact Section */}
      <div className="mt-auto rounded-2xl bg-moringa p-4 pt-4">
        <h3 className="mb-2 text-center font-mono text-xs font-medium uppercase tracking-[0.16em] text-yellow">
          Your impact
        </h3>
        <p className="text-center text-xs leading-relaxed text-fufu/90">
          {isAuthenticated && co2Saved !== null ? (
            <>
              You've saved about <strong className="text-yellow">{formatImpactKg(co2Saved)}</strong>{' '}
              of CO
              <sub>2</sub>e so far (estimate). Keep it up!
            </>
          ) : (
            'Sign in to track your food-waste impact.'
          )}
        </p>
      </div>
    </div>
  );
};

export default ShopSidebar;
