import Categories from '../Components/Categories';
import PageNavbar from '../Components/PageNavbar';
import Products from '../Components/Products';
import ShopFilters from '../Components/shop/ShopFilters';
import { DEFAULT_FILTERS, priceBounds } from '../Components/shop/filterLogic';
import SEO from '../Components/SEO';
import { useAppContext } from '../context/AppContext';
import React, { useMemo, useRef, useState } from 'react';

const Shop = () => {
  const { products } = useAppContext();
  const [filters, setFilters] = useState(DEFAULT_FILTERS);
  const bounds = useMemo(() => priceBounds(products), [products]);
  const productsRef = useRef();

  return (
    <div className="bg-white min-h-screen pt-16 md:pt-[72px]">
      <SEO
        title="Shop"
        description="Browse surplus food deals from local businesses near you. Save up to 70% on quality food while reducing waste."
        keywords="surplus food, discount food, food deals, Kigali, food near me"
      />
      <PageNavbar onMobileFilterClick={() => productsRef.current?.openMobileSort()} />
      <h1 className="sr-only">Shop surplus food deals</h1>
      {/* Categories and filters stay under the navbar while the deals scroll
          (desktop; on phones the tall tile strip would cover too much). */}
      <div className="md:sticky md:top-[72px] md:z-20">
        <Categories />
        <ShopFilters filters={filters} setFilters={setFilters} bounds={bounds} />
      </div>

      <div className="mx-auto max-w-[1440px] px-6 pb-12 pt-6 md:px-8 lg:px-12 xl:px-16">
        <Products ref={productsRef} filters={filters} setFilters={setFilters} />
      </div>
    </div>
  );
};

export default Shop;
