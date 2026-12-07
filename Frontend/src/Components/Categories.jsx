import { categories } from '../assets/assets';
import React from 'react';
import { useNavigate, useParams } from 'react-router-dom';
import { getCategoryBackend } from '../utils/transforms';

const TINTS = [
  'bg-tile-lime',
  'bg-tile-peach',
  'bg-yellow',
  'bg-tile-mint',
  'bg-fufu-dim',
  'bg-tile-peach',
  'bg-tile-lime',
];

/*
 * Category strip (from the revamp-ui branch): a row of square tiles that
 * scrolls sideways on small screens and fills the width on large ones. The
 * category you are on is a Moringa tile with yellow text.
 */
const Categories = () => {
  const navigate = useNavigate();
  const { category: active } = useParams();
  const activeBackend = active ? getCategoryBackend(active) : null;

  return (
    <nav aria-label="Food categories" className="border-b border-fufu-border bg-fufu">
      <ul className="mx-auto flex max-w-[1440px] snap-x overflow-x-auto lg:grid lg:grid-cols-7">
        {categories.map((c, i) => {
          const isActive = activeBackend && activeBackend === getCategoryBackend(c.path);
          return (
            <li key={c.path} className="w-[132px] shrink-0 snap-start sm:w-[160px] lg:w-auto">
              <button
                type="button"
                onClick={() => {
                  navigate(`/shop/${c.path.toLowerCase()}`);
                  window.scrollTo(0, 0);
                }}
                aria-current={isActive ? 'page' : undefined}
                className={`group relative flex h-[132px] w-full cursor-pointer flex-col justify-between overflow-hidden p-3 text-left transition-colors sm:h-[150px] ${
                  isActive ? 'bg-moringa text-yellow' : `${TINTS[i % TINTS.length]} text-moringa`
                }`}
              >
                <span className="relative z-10 font-mono text-[10px] font-medium uppercase tracking-[0.2em]">
                  0{i + 1}
                </span>
                <img
                  loading="lazy"
                  decoding="async"
                  src={c.image}
                  alt=""
                  width={64}
                  height={64}
                  className="absolute bottom-[18%] right-[-10%] h-auto w-[66%] max-w-[110px] transition-transform group-hover:scale-105"
                />
                <span className="relative z-10 max-w-[10ch] text-[14px] font-bold leading-tight">
                  {c.text}
                </span>
              </button>
            </li>
          );
        })}
      </ul>
    </nav>
  );
};

export default Categories;
