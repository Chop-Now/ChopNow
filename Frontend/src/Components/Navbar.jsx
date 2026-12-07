import React, { useState, useEffect } from 'react';
import { Link, useLocation } from 'react-router-dom';
import { LogIn, Smartphone } from 'lucide-react';
// eslint-disable-next-line no-unused-vars
import { motion } from 'motion/react';

// Hover: a light underline under the whole label (text colour unchanged).
// The section you are in keeps a yellow underline. The underline is the inner span's
// ::after, so it spans the text, not the padding.
const linkClass =
  'group px-3 py-2 text-[13px] font-medium whitespace-nowrap text-fufu/90 transition-colors hover:text-fufu';
const underline = (active) =>
  `relative after:absolute after:-bottom-1.5 after:left-0 after:h-0.5 after:w-full after:rounded-full after:transition-transform after:duration-200 after:content-[''] ${
    active
      ? 'after:scale-x-100 after:bg-yellow'
      : 'after:origin-left after:scale-x-0 after:bg-fufu/70 group-hover:after:scale-x-100'
  }`;

// Links inside the phone side menu: full-width rows, a little larger.
const drawerLinkClass =
  'block rounded-lg px-3 py-3 text-[15px] font-medium text-fufu transition-colors hover:bg-fufu/10';

const Navbar = ({ containerStyles, setMenuOpened, menuOpened, large = false }) => {
  const [activeSection, setActiveSection] = useState('');
  const { pathname } = useLocation();
  const onHome = pathname === '/';

  // The section links scroll the home page, so they only make sense there.
  const navLinks = onHome
    ? [
        { path: '#howItWorks', title: 'How It Works' },
        // { path: '#testimonials', title: 'Testimonials' },
        // { path: '#advisors', title: 'Advisors' },
        { path: '#whyChopNow', title: 'Why ChopNow' },
        { path: '#faqs', title: 'FAQs' },
      ]
    : [];

  useEffect(() => {
    const handleScroll = () => {
      const sections = navLinks.map((link) => link.path.substring(1));
      const scrollPosition = window.scrollY + 100;
      for (const section of sections) {
        const element = document.getElementById(section);
        if (element) {
          const { offsetTop, offsetHeight } = element;
          if (scrollPosition >= offsetTop && scrollPosition < offsetTop + offsetHeight) {
            setActiveSection(`#${section}`);
            return;
          }
        }
      }

      // Clear active section if not in any tracked section
      setActiveSection('');
    };

    window.addEventListener('scroll', handleScroll);
    handleScroll();
    return () => window.removeEventListener('scroll', handleScroll);
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [onHome]);

  // From the phone menu, scroll once it has closed (the page is scroll-locked while it is open).
  const scrollTo = (id) => {
    const go = () => document.getElementById(id)?.scrollIntoView({ behavior: 'smooth' });
    if (menuOpened) setTimeout(go, 60);
    else go();
  };

  const handleClick = (path) => {
    setMenuOpened(false);
    scrollTo(path.substring(1));
  };

  return (
    <nav className={containerStyles}>
      {navLinks.map((link, index) => (
        <motion.a
          href={link.path}
          onClick={(e) => {
            e.preventDefault();
            handleClick(link.path);
          }}
          key={link.title}
          initial={{ opacity: 0, y: -20 }}
          animate={{ opacity: 1, y: 0 }}
          transition={{ duration: 0.3, delay: index * 0.1 }}
          className={large ? drawerLinkClass : linkClass}
        >
          <span className={large ? '' : underline(activeSection === link.path)}>{link.title}</span>
        </motion.a>
      ))}
      {!onHome && (
        <Link
          to="/"
          onClick={() => setMenuOpened(false)}
          className={large ? drawerLinkClass : linkClass}
        >
          <span className={large ? '' : underline(false)}>Home</span>
        </Link>
      )}
      {menuOpened && (
        <motion.div
          className="mt-auto w-full border-t border-fufu/10 pt-4"
          initial={{ opacity: 0, y: -10 }}
          animate={{ opacity: 1, y: 0 }}
          transition={{ duration: 0.3 }}
        >
          <Link
            to="/login"
            onClick={() => setMenuOpened(false)}
            className="mt-2 flex h-11 w-full items-center justify-center gap-2 rounded-lg border border-fufu/40 px-6 text-[13px] font-semibold text-fufu transition hover:bg-fufu/10 active:scale-95"
          >
            <LogIn size={16} aria-hidden="true" />
            Get Started
          </Link>
          <a
            href="/#getTheApp"
            onClick={(e) => {
              setMenuOpened(false);
              if (!onHome) return;
              e.preventDefault();
              scrollTo('getTheApp');
            }}
            className="mt-3 flex h-11 w-full items-center justify-center gap-2 rounded-lg bg-yellow px-6 text-[13px] font-semibold text-char transition hover:bg-yellow-dark active:scale-95"
          >
            <Smartphone size={16} aria-hidden="true" />
            Get the app
          </a>
        </motion.div>
      )}
    </nav>
  );
};

export default Navbar;
