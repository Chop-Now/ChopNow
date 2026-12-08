import { categories } from '../assets/assets';
import React from 'react';
import { useNavigate } from 'react-router-dom';

const Categories = () => {
  const navigate = useNavigate();

  return (
    <div className="mt-8 px-6 md:px-8 lg:px-18">
      <style>{`
        .marquee-inner {
          animation: marqueeScroll linear infinite;
        }

        @keyframes marqueeScroll {
          0% {
            transform: translateX(0%);
          }
          100% {
            transform: translateX(-50%);
          }
        }

        .marquee-container {
          position: relative;
        }

        .marquee-container::before,
        .marquee-container::after {
          content: '';
          position: absolute;
          top: 0;
          bottom: 0;
          width: 100px;
          z-index: 10;
          pointer-events: none;
        }

        .marquee-container::before {
          left: 0;
          background: linear-gradient(to right, rgba(246, 255, 249, 1), rgba(246, 255, 249, 0));
        }

        .marquee-container::after {
          right: 0;
          background: linear-gradient(to left, rgba(246, 255, 249, 1), rgba(246, 255, 249, 0));
        }
      `}</style>

      <div className="marquee-container overflow-hidden">
        <div
          className="marquee-inner flex will-change-transform gap-4"
          style={{ animationDuration: '30s' }}
        >
          {/* Render categories multiple times for seamless loop */}
          {[...Array(4)].map((_, setIndex) => (
            <React.Fragment key={setIndex}>
              {categories.map((category, index) => (
                <div
                  key={`${setIndex}-${index}`}
                  className="group flex shrink-0 cursor-pointer flex-col items-center justify-center gap-1.5 rounded-2xl border border-surface-border bg-white px-2 py-3 shadow-[0_2px_10px_rgba(15,61,46,0.06)] transition-colors hover:border-moringa"
                  style={{
                    minWidth: '105px',
                    maxWidth: '105px',
                  }}
                  onClick={() => {
                    navigate(`/shop/${category.path.toLowerCase()}`);
                    scrollTo(0, 0);
                  }}
                >
                  <img
                    loading="lazy"
                    decoding="async"
                    src={category.image}
                    alt={category.text}
                    width={64}
                    height={64}
                    className="group-hover:scale-110 transition max-w-16"
                  />
                  <p className="text-center text-xs font-semibold text-moringa">{category.text}</p>
                </div>
              ))}
            </React.Fragment>
          ))}
        </div>
      </div>
    </div>
  );
};

export default Categories;
