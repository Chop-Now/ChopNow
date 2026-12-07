import React, { useState, useEffect } from 'react';
import { Link, useLocation } from 'react-router-dom';
// eslint-disable-next-line no-unused-vars
import { motion } from 'motion/react';

const linkClass =
  'px-3 py-2 rounded-full text-sm font-medium whitespace-nowrap text-fufu/90 hover:text-fufu hover:bg-fufu/10';

const Navbar = ({ containerStyles, setMenuOpened, menuOpened }) => {
  const [activeSection, setActiveSection] = useState('');
  const { pathname } = useLocation();
  const onHome = pathname === '/';

  // The section links scroll the home page, so they only make sense there.
  const navLinks = onHome
    ? [
        { path: '#howItWorks', title: 'How It Works' },
        // { path: '#testimonials', title: 'Testimonials' },
        // { path: '#advisors', title: 'Advisors' },
        { path: '#Milestones', title: 'Milestones' },
        { path: '#AboutUs', title: 'About Us' },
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

  const handleClick = (path) => {
    setMenuOpened(false);
    const element = document.getElementById(path.substring(1));
    if (element) {
      element.scrollIntoView({ behavior: 'smooth' });
    }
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
          whileHover={{ scale: 1.05 }}
          className={`${activeSection === link.path ? "relative after:content-[''] after:w-[40%] after:h-1 after:rounded-full after:bg-yellow after:absolute after:-bottom-0.5 after:right-3" : ''} ${linkClass}`}
        >
          {link.title}
        </motion.a>
      ))}
      {!onHome && (
        <Link to="/" onClick={() => setMenuOpened(false)} className={linkClass}>
          Home
        </Link>
      )}
      <Link
        to="/vendors"
        onClick={() => setMenuOpened(false)}
        aria-current={pathname === '/vendors' ? 'page' : undefined}
        className={`${linkClass} ${pathname === '/vendors' ? 'bg-fufu/10 text-fufu' : ''}`}
      >
        For Vendors
      </Link>
      {menuOpened && (
        <motion.div
          className="w-full"
          initial={{ opacity: 0, y: -10 }}
          animate={{ opacity: 1, y: 0 }}
          transition={{ duration: 0.3 }}
        >
          <Link
            to="/login"
            onClick={() => setMenuOpened(false)}
            className="mt-2 flex h-11 w-full items-center justify-center rounded-lg border border-fufu/40 px-6 text-sm font-semibold text-fufu transition hover:bg-fufu/10 active:scale-95"
          >
            Get Started
          </Link>
          <a
            href="/#getTheApp"
            onClick={(e) => {
              setMenuOpened(false);
              if (!onHome) return;
              e.preventDefault();
              document.getElementById('getTheApp')?.scrollIntoView({ behavior: 'smooth' });
            }}
            className="mt-3 flex h-11 w-full items-center justify-center rounded-lg bg-yellow px-6 text-sm font-semibold text-char transition hover:bg-yellow-dark active:scale-95"
          >
            Get the app
          </a>
        </motion.div>
      )}
    </nav>
  );
};

export default Navbar;
