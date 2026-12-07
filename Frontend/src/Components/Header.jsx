import React, { useEffect, useState } from 'react';
import { createPortal } from 'react-dom';
import { Link, useLocation } from 'react-router-dom';
// eslint-disable-next-line no-unused-vars
import { motion } from 'motion/react';
import { assets } from '../assets/assets.js';
import Navbar from './Navbar.jsx';
import { useAppContext } from '../context/AppContext';
import { LayoutDashboard, LogIn, Menu, Smartphone, X } from 'lucide-react';

/**
 * Phone menu: a panel that slides in from the right over a dimmed page, like the
 * shop's cart drawer. Escape, the backdrop or picking a link closes it.
 */
const MobileMenu = ({ open, onClose, children }) => {
  useEffect(() => {
    if (!open) return undefined;
    const onKey = (e) => e.key === 'Escape' && onClose();
    document.addEventListener('keydown', onKey);
    const previous = document.body.style.overflow;
    document.body.style.overflow = 'hidden';
    return () => {
      document.removeEventListener('keydown', onKey);
      document.body.style.overflow = previous;
    };
  }, [open, onClose]);

  return (
    <div
      className={`fixed inset-0 z-[60] lg:hidden transition-[visibility] duration-300 ${open ? 'visible' : 'pointer-events-none invisible'}`}
      aria-hidden={!open}
    >
      <div
        onClick={onClose}
        className={`absolute inset-0 bg-char/50 transition-opacity duration-300 ${open ? 'opacity-100' : 'opacity-0'}`}
      />
      <aside
        id="mobile-menu"
        role="dialog"
        aria-modal="true"
        aria-label="Menu"
        className={`absolute inset-y-0 right-0 flex w-[85vw] max-w-sm flex-col bg-moringa shadow-2xl transition-transform duration-300 ease-out ${
          open ? 'translate-x-0' : 'translate-x-full'
        }`}
      >
        <div className="flex items-center justify-between border-b border-fufu/10 px-5 py-4">
          <Link
            to="/"
            onClick={onClose}
            aria-label="ChopNow home"
            className="flex items-center gap-2"
          >
            <img src={assets.logomarkyellow} alt="" className="h-7 w-7" />
            <span className="font-wordmark text-xl font-extrabold tracking-tight text-fufu">
              ChopNow
            </span>
          </Link>
          <button
            type="button"
            onClick={onClose}
            aria-label="Close menu"
            className="cursor-pointer rounded-md p-1.5 text-fufu hover:bg-fufu/10"
          >
            <X size={22} strokeWidth={2} />
          </button>
        </div>
        {children}
      </aside>
    </div>
  );
};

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
        {/*Navbar (desktop). On phones the same links live in the side menu below.*/}
        <div className="flex items-center justify-center flex-1">
          <Navbar
            setMenuOpened={setMenuOpened}
            menuOpened={false}
            containerStyles="hidden lg:flex gap-x-5 xl:gap-x-1 medium-15 p-1"
          />
        </div>
        {/*Button and menu*/}
        <div className="flex flex-1 items-center justify-end gap-x-4 sm:gap-x-8">
          <button
            onClick={toggleMenu}
            className="relative -mr-2 flex h-11 w-11 items-center justify-center lg:hidden cursor-pointer focus:outline-none focus-visible:ring-2 focus-visible:ring-yellow text-fufu rounded"
            aria-label={menuOpened ? 'Close navigation menu' : 'Open navigation menu'}
            aria-expanded={menuOpened}
            aria-controls="mobile-menu"
          >
            <Menu
              className={`absolute inset-0 m-auto h-6 w-6 transition-opacity duration-700 ${
                menuOpened ? 'opacity-0' : 'opacity-100'
              }`}
              strokeWidth={3}
              aria-hidden="true"
            />
            <X
              className={`absolute inset-0 m-auto h-6 w-6 transition-opacity duration-700 ${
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
      {typeof document !== 'undefined' &&
        createPortal(
          <MobileMenu open={menuOpened} onClose={() => setMenuOpened(false)}>
            <Navbar
              setMenuOpened={setMenuOpened}
              menuOpened={menuOpened}
              large
              containerStyles="flex flex-1 flex-col items-stretch gap-1 overflow-y-auto px-4 py-4"
            />
          </MobileMenu>,
          document.body
        )}
    </motion.header>
  );
};

export default Header;
