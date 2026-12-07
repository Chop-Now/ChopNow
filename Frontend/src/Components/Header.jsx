import React, { useState } from 'react';
import { Link, useLocation } from 'react-router-dom';
// eslint-disable-next-line no-unused-vars
import { motion } from 'motion/react';
import { assets } from '../assets/assets.js';
import Navbar from './Navbar.jsx';
import { useAppContext } from '../context/AppContext';
import { LayoutDashboard, LogIn, Menu, Smartphone, X } from 'lucide-react';

const Header = () => {
  const [menuOpened, setMenuOpened] = useState(false);
  const [isScrolled, setIsScrolled] = useState(false);
  const toggleMenu = () => setMenuOpened((prev) => !prev);
  // Signed-in admins can browse the public site (see HomeRoute): give them a way back.
  const { isAuthenticated, activeRole, user } = useAppContext();
  const isAdmin = isAuthenticated && (activeRole || user?.activeRole || user?.role) === 'admin';
  const { pathname } = useLocation();

  // "Get the app" goes to the Apps section on the home page. On home, scroll
  // there smoothly; elsewhere the link loads "/#getTheApp" and Home scrolls.
  const goToApp = (e) => {
    setMenuOpened(false);
    if (pathname !== '/') return;
    e.preventDefault();
    document.getElementById('getTheApp')?.scrollIntoView({ behavior: 'smooth' });
  };

  React.useEffect(() => {
    const handleScroll = () => {
      setIsScrolled(window.scrollY > 50);
    };
    window.addEventListener('scroll', handleScroll);
    return () => window.removeEventListener('scroll', handleScroll);
  }, []);

  return (
    <motion.header
      initial={{ y: -100, opacity: 0 }}
      animate={{ y: 0, opacity: 1 }}
      transition={{ duration: 0.5, ease: 'easeOut' }}
      className={`${isScrolled ? 'fixed bg-moringa/95 backdrop-blur-md shadow-md' : 'absolute bg-moringa'} top-0 left-0 right-0 z-50 py-3 border-b border-fufu/10 transition-all duration-300`}
    >
      {/* Container */}
      <div className="mx-auto max-w-[1440px] px-4 lg:px-12 flex items-center justify-between">
        {/* Logo*/}
        <motion.div
          className="flex flex-1"
          initial={{ x: -50, opacity: 0 }}
          animate={{ x: 0, opacity: 1 }}
          transition={{ duration: 0.5, delay: 0.2 }}
        >
          {/* Yellow mark + light wordmark on Moringa. The wordmark is real
              text in Poppins: the SVG wordmarks use live <text>, which can't
              load page fonts and falls back to a serif. */}
          <Link to="/" aria-label="ChopNow home" className="flex min-h-11 items-center gap-2">
            <img src={assets.logomarkyellow} alt="" className="h-8 w-8" />
            <span className="font-wordmark text-2xl font-extrabold tracking-tight text-fufu">
              ChopNow
            </span>
          </Link>
        </motion.div>
        {/*Navbar*/}
        <div className="flex items-center justify-center flex-1">
          <Navbar
            setMenuOpened={setMenuOpened}
            menuOpened={menuOpened}
            containerStyles={`${
              menuOpened
                ? 'flex items-start flex-col gap-y-4 fixed top-[4.25rem] left-0 right-0 p-6 bg-moringa shadow-md w-full border-b border-fufu/10 z-50'
                : 'hidden lg:flex gap-x-5 xl:gap-x-1 medium-15 p-1'
            }`}
          />
        </div>
        {/*Button and menu*/}
        <div className="flex flex-1 items-center justify-end gap-x-4 sm:gap-x-8">
          <button
            onClick={toggleMenu}
            className="relative lg:hidden w-7 h-6 cursor-pointer focus:outline-none focus-visible:ring-2 focus-visible:ring-yellow text-fufu rounded"
            aria-label={menuOpened ? 'Close navigation menu' : 'Open navigation menu'}
            aria-expanded={menuOpened}
          >
            <Menu
              className={`absolute inset-0 transition-opacity duration-700 ${
                menuOpened ? 'opacity-0' : 'opacity-100'
              }`}
              strokeWidth={3}
              aria-hidden="true"
            />
            <X
              className={`absolute inset-0 transition-opacity duration-700 ${
                menuOpened ? 'opacity-100' : 'opacity-0'
              }`}
              strokeWidth={3}
              aria-hidden="true"
            />
          </button>
          {/* Get Started + Get the app. On Moringa a Moringa fill would vanish:
              the primary CTA is Now Yellow with Char text (root CLAUDE.md). */}
          <motion.div
            className="hidden lg:flex items-center gap-3"
            initial={{ x: 50, opacity: 0 }}
            animate={{ x: 0, opacity: 1 }}
            transition={{ duration: 0.5, delay: 0.4 }}
          >
            <Link
              to={isAdmin ? '/admin' : '/login'}
              className="flex h-11 items-center justify-center gap-2 whitespace-nowrap rounded-lg px-4 text-[13px] font-semibold text-fufu transition hover:bg-fufu/10 active:scale-95"
            >
              {isAdmin ? (
                <LayoutDashboard size={16} aria-hidden="true" />
              ) : (
                <LogIn size={16} aria-hidden="true" />
              )}
              {isAdmin ? 'Admin dashboard' : 'Get Started'}
            </Link>
            <a
              href="/#getTheApp"
              onClick={goToApp}
              className="flex h-11 items-center justify-center gap-2 whitespace-nowrap rounded-lg bg-yellow px-5 text-[13px] font-semibold text-char transition hover:bg-yellow-dark active:scale-95"
            >
              <Smartphone size={16} aria-hidden="true" />
              Get the app
            </a>
          </motion.div>
        </div>
      </div>
    </motion.header>
  );
};

export default Header;
