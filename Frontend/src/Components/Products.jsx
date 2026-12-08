import React, { useEffect, useState } from 'react';
import { useAppContext } from '../context/AppContext';
import ProductCard from './ProductCard';
import { getCategoryBackend } from '../utils/transforms';
import { DEFAULT_FILTERS, activeFilterCount, visibleDeals, sortDeals } from './shop/filterLogic';

// `filters` comes from the shop's filter chips (Components/shop/ShopFilters.jsx).
const Products = ({ filters, setFilters, category }) => {
  const { sortBy } = filters;
  const { products, searchQuery, productsLoading } = useAppContext();
  const [filteredProducts, setFilteredProducts] = useState([]);
  const [currentPage, setCurrentPage] = useState(1);
  const [isMobile, setIsMobile] = useState(false);

  // Check if mobile
  useEffect(() => {
    const checkMobile = () => setIsMobile(window.innerWidth < 768);
    checkMobile();
    window.addEventListener('resize', checkMobile);
    return () => window.removeEventListener('resize', checkMobile);
  }, []);

  // 12 fills three rows of four on wide screens
  const productsPerPage = isMobile ? 10 : 12;

  useEffect(() => {
    // Ensure products is an array before filtering
    if (!Array.isArray(products)) {
      // eslint-disable-next-line react-hooks/set-state-in-effect
      setFilteredProducts([]);
      return;
    }

    // Same rules as the phone filter panel's count (shop/filterLogic.js).
    const filtered = sortDeals(
      visibleDeals(products, { category, searchQuery, filters }, getCategoryBackend),
      sortBy
    );

    setFilteredProducts(filtered);
    setCurrentPage(1); // Reset to page 1 when filters change
  }, [products, searchQuery, filters, sortBy, category]);

  // Pagination calculations
  const totalPages = Math.ceil(filteredProducts.length / productsPerPage);
  const indexOfLastProduct = currentPage * productsPerPage;
  const indexOfFirstProduct = indexOfLastProduct - productsPerPage;
  const currentProducts = filteredProducts.slice(indexOfFirstProduct, indexOfLastProduct);

  // Generate page numbers to display (max 5)
  const getPageNumbers = () => {
    const pages = [];
    const maxPages = 5;

    if (totalPages <= maxPages) {
      for (let i = 1; i <= totalPages; i++) {
        pages.push(i);
      }
    } else {
      if (currentPage <= 3) {
        for (let i = 1; i <= maxPages; i++) {
          pages.push(i);
        }
      } else if (currentPage >= totalPages - 2) {
        for (let i = totalPages - maxPages + 1; i <= totalPages; i++) {
          pages.push(i);
        }
      } else {
        for (let i = currentPage - 2; i <= currentPage + 2; i++) {
          pages.push(i);
        }
      }
    }

    return pages;
  };

  const handlePageChange = (pageNumber) => {
    setCurrentPage(pageNumber);
    window.scrollTo({ top: 0, behavior: 'smooth' });
  };

  return (
    <>
      <div className="mt-1 flex flex-col relative">
        {/* With a filter on: "N results" and Reset (keeps the sort order). The
            old "Fresh Deals Near You" title is gone: the sort says what this is. */}
        {activeFilterCount(filters) > 0 && (
          <div className="flex items-center justify-between gap-4">
            <p className="text-xl font-semibold text-char md:text-2xl" role="status">
              {productsLoading
                ? 'Searching...'
                : `${filteredProducts.length} ${filteredProducts.length === 1 ? 'result' : 'results'}`}
            </p>
            <button
              type="button"
              onClick={() => setFilters((f) => ({ ...DEFAULT_FILTERS, sortBy: f.sortBy }))}
              className="h-10 cursor-pointer rounded-full bg-moringa/5 px-4 text-sm font-semibold text-moringa hover:bg-moringa/10"
            >
              Reset
            </button>
          </div>
        )}

        {/* Loading State: placeholder cards hold the grid's space so the page doesn't jump */}
        {productsLoading && (
          <div
            className="mt-3 grid grid-cols-2 gap-x-3 gap-y-6 sm:gap-x-6 sm:gap-y-8 lg:grid-cols-3 xl:grid-cols-4"
            role="status"
            aria-label="Loading products"
          >
            {Array.from({ length: 8 }).map((_, i) => (
              <div key={i} className="animate-pulse">
                <div className="aspect-[4/3] rounded-2xl bg-moringa/10 sm:aspect-[2/1]" />
                <div className="mt-3 h-5 w-2/3 rounded bg-moringa/10" />
                <div className="mt-2 h-4 w-1/2 rounded bg-moringa/10" />
              </div>
            ))}
          </div>
        )}

        {/* Empty State */}
        {!productsLoading && currentProducts.length === 0 && (
          <div className="flex flex-col items-center justify-center py-16 text-center">
            <div className="w-20 h-20 bg-gray-100 rounded-full flex items-center justify-center mb-4">
              <svg
                className="w-10 h-10 text-gray-500"
                fill="none"
                viewBox="0 0 24 24"
                stroke="currentColor"
              >
                <path
                  strokeLinecap="round"
                  strokeLinejoin="round"
                  strokeWidth={1.5}
                  d="M19 11H5m14 0a2 2 0 012 2v6a2 2 0 01-2 2H5a2 2 0 01-2-2v-6a2 2 0 012-2m14 0V9a2 2 0 00-2-2M5 11V9a2 2 0 012-2m0 0V5a2 2 0 012-2h6a2 2 0 012 2v2M7 7h10"
                />
              </svg>
            </div>
            <h3 className="text-lg font-medium text-gray-700 mb-1">
              {products.some((p) => p?.inStock) ? 'No products found' : 'No deals right now'}
            </h3>
            <p className="text-sm text-gray-500 max-w-xs">
              {!products.some((p) => p?.inStock)
                ? 'Vendors post fresh surplus food every day. Check back soon.'
                : category
                  ? `No ${category} products available at the moment.`
                  : 'No products match your search criteria.'}
            </p>
          </div>
        )}

        {/* Product Grid */}
        {!productsLoading && currentProducts.length > 0 && (
          <div className="mt-3 grid grid-cols-2 gap-x-3 gap-y-6 sm:gap-x-6 sm:gap-y-8 lg:grid-cols-3 xl:grid-cols-4">
            {currentProducts.map((product, index) => (
              <ProductCard key={product._id || index} product={product} priority={index < 4} />
            ))}
          </div>
        )}

        {/* Pagination absolutely positioned so sidebar matches only grid height */}
        {!productsLoading && totalPages > 1 && (
          <div className="absolute left-0 right-0 top-full mt-8 flex items-center justify-center w-full">
            <div className="flex items-center justify-between w-full max-w-80 text-gray-500 font-medium">
              <button
                type="button"
                aria-label="prev"
                className="rounded-full bg-slate-200/50 cursor-pointer disabled:opacity-50 disabled:cursor-not-allowed"
                onClick={() => handlePageChange(currentPage - 1)}
                disabled={currentPage === 1}
              >
                <svg
                  width="40"
                  height="40"
                  viewBox="0 0 40 40"
                  fill="none"
                  xmlns="http://www.w3.org/2000/svg"
                >
                  <path
                    d="M22.499 12.85a.9.9 0 0 1 .57.205l.067.06a.9.9 0 0 1 .06 1.206l-.06.066-5.585 5.586-.028.027.028.027 5.585 5.587a.9.9 0 0 1 .06 1.207l-.06.066a.9.9 0 0 1-1.207.06l-.066-.06-6.25-6.25a1 1 0 0 1-.158-.212l-.038-.08a.9.9 0 0 1-.03-.606l.03-.083a1 1 0 0 1 .137-.226l.06-.066 6.25-6.25a.9.9 0 0 1 .635-.263Z"
                    fill="#475569"
                    stroke="#475569"
                    strokeWidth=".078"
                  />
                </svg>
              </button>

              <div className="flex items-center gap-2 text-sm font-medium">
                {getPageNumbers().map((pageNum) => (
                  <button
                    key={pageNum}
                    onClick={() => handlePageChange(pageNum)}
                    className={`h-10 w-10 flex items-center justify-center aspect-square cursor-pointer ${
                      currentPage === pageNum ? 'border rounded-full' : ''
                    }`}
                    style={
                      currentPage === pageNum
                        ? {
                            color: 'var(--color-solid)',
                            borderColor: 'var(--color-solid)',
                          }
                        : {}
                    }
                  >
                    {pageNum}
                  </button>
                ))}
              </div>

              <button
                type="button"
                aria-label="next"
                className="rounded-full bg-slate-200/50 cursor-pointer disabled:opacity-50 disabled:cursor-not-allowed"
                onClick={() => handlePageChange(currentPage + 1)}
                disabled={currentPage === totalPages}
              >
                <svg
                  className="rotate-180"
                  width="40"
                  height="40"
                  viewBox="0 0 40 40"
                  fill="none"
                  xmlns="http://www.w3.org/2000/svg"
                >
                  <path
                    d="M22.499 12.85a.9.9 0 0 1 .57.205l.067.06a.9.9 0 0 1 .06 1.206l-.06.066-5.585 5.586-.028.027.028.027 5.585 5.587a.9.9 0 0 1 .06 1.207l-.06.066a.9.9 0 0 1-1.207.06l-.066-.06-6.25-6.25a1 1 0 0 1-.158-.212l-.038-.08a.9.9 0 0 1-.03-.606l.03-.083a1 1 0 0 1 .137-.226l.06-.066 6.25-6.25a.9.9 0 0 1 .635-.263Z"
                    fill="#475569"
                    stroke="#475569"
                    strokeWidth=".078"
                  />
                </svg>
              </button>
            </div>
          </div>
        )}
      </div>
    </>
  );
};

Products.displayName = 'Products';

export default Products;
