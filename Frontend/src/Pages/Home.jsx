import React, { useEffect } from 'react';
import { useLocation } from 'react-router-dom';
import toast from 'react-hot-toast';
import Hero from '../Components/Hero';
import Apps from '../Components/Apps';
// import Advisors from '../Components/Advisors';
// import Testimonials from '../Components/Testimonials';
import WhyChopNow from '../Components/WhyChopNow';
import HomeFaq from '../Components/HomeFaq';
import HowItWorks from '../Components/HowItWorks';
import AppShowcase from '../Components/AppShowcase';
import Header from '../Components/Header';
import Footer from '../Components/Footer';
import SEO from '../Components/SEO';

const Home = () => {
  const { hash } = useLocation();

  // Links like "/#getTheApp" from other pages: the SPA renders after the
  // browser's own anchor jump, so scroll once the section exists.
  useEffect(() => {
    if (!hash) return;
    // Brevo's newsletter confirmation link lands on "/#subscribed".
    if (hash === '#subscribed') {
      toast.success("You're subscribed. Thanks for joining the ChopNow newsletter!");
      return;
    }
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
      {/* <Testimonials /> */}
      {/* <Advisors /> */}
      <WhyChopNow />
      <Apps />
      <HomeFaq />
      <Footer />
    </div>
  );
};

export default Home;
