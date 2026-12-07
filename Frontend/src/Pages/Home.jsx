import React, { useEffect } from 'react';
import { useLocation } from 'react-router-dom';
import Hero from '../Components/Hero';
import Apps from '../Components/Apps';
// import Advisors from '../Components/Advisors';
// import Testimonials from '../Components/Testimonials';
import Milestones from '../Components/Milestones';
import AboutUs from '../Components/AboutUs';
import HowItWorks from '../Components/HowItWorks';
import AppShowcase from '../Components/AppShowcase';
import VendorSection from '../Components/VendorSection';
import Innovation from '../Components/Innovation';
import Header from '../Components/Header';
import Footer from '../Components/Footer';
import SEO from '../Components/SEO';

const Home = () => {
  const { hash } = useLocation();

  // Links like "/#getTheApp" from other pages: the SPA renders after the
  // browser's own anchor jump, so scroll once the section exists.
  useEffect(() => {
    if (!hash) return;
    const t = setTimeout(
      () => document.getElementById(hash.slice(1))?.scrollIntoView({ behavior: 'smooth' }),
      100
    );
    return () => clearTimeout(t);
  }, [hash]);

  return (
    // bg-scaffold scopes the new brand ground to this page. Once the rest of the
    // site is migrated off the legacy green palette, move this to `body` in
    // index.css and drop the wrapper.
    <div className="bg-scaffold">
      <SEO
        title="Save Food, Save Money, Save the Planet"
        description="ChopNow connects you with surplus food from local businesses at discounted prices. Reduce food waste and save money in Kigali, Rwanda."
      />
      <Header />
      <Hero />
      <HowItWorks />
      <AppShowcase />
      <VendorSection />
      <Innovation />
      {/* <Testimonials /> */}
      {/* <Advisors /> */}
      <Milestones />
      <AboutUs />
      <Apps />
      <Footer />
    </div>
  );
};

export default Home;
