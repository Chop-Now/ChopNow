import Breadcrumb from '../Components/Breadcrumb';
import PageNavbar from '../Components/PageNavbar';
import SEO from '../Components/SEO';
import Products from '../Components/Products';
import Categories from '../Components/Categories';
import ShopFilters from '../Components/shop/ShopFilters';
import { DEFAULT_FILTERS, priceBounds } from '../Components/shop/filterLogic';
import { useAppContext } from '../context/AppContext';
import React, { useMemo, useRef, useState } from 'react';
import { useParams } from 'react-router-dom';
import { getCategoryBackend, getCategoryDisplay } from '../utils/transforms';

const CategoryPage = () => {
  const { category } = useParams();
  const { products } = useAppContext();
  const [filters, setFilters] = useState(DEFAULT_FILTERS);
  const bounds = useMemo(() => priceBounds(products), [products]);
  const productsRef = useRef();

  // Capitalize first letter of category for display (with fallback)
  // "/shop/vegetables" and "/shop/fruit-veg" both read as "Fruits & Vegetables";
  // anything we don't recognise falls back to the path, tidied up.
  const knownBackend = category ? getCategoryBackend(category) : null;
  const displayCategory = !category
    ? 'All Products'
    : knownBackend && (knownBackend !== 'other' || category.toLowerCase() === 'other')
      ? getCategoryDisplay(knownBackend)
      : category.charAt(0).toUpperCase() + category.slice(1).replace(/-/g, ' ');

  return (
    <div className="bg-white min-h-screen pt-16 md:pt-[72px]">
      <SEO
        title={`${displayCategory} deals`}
        description={`Discounted surplus ${displayCategory.toLowerCase()} from local shops on ChopNow.`}
      />
      <PageNavbar onMobileFilterClick={() => productsRef.current?.openMobileSort()} />

      {/* Categories and filters stay under the navbar while the deals scroll
          (desktop; on phones the tall tile strip would cover too much). */}
      <div className="md:sticky md:top-[72px] md:z-20">
        <Categories />
        <ShopFilters filters={filters} setFilters={setFilters} bounds={bounds} />
      </div>

      <div className="mx-auto max-w-[1440px] px-6 pb-20 pt-6 md:px-8 lg:px-12 xl:px-16">
        <Breadcrumb category={displayCategory} />
        <h1 className="sr-only">{displayCategory} deals</h1>
        <div className="mt-6">
          <Products
            ref={productsRef}
            filters={filters}
            setFilters={setFilters}
            category={category}
          />
        </div>
      </div>
    </div>
  );
};

export default CategoryPage;
