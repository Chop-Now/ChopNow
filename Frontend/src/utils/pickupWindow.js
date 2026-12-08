// A pickup window, in words. Within one day it is just the times ("07:49 PM - 09:00 PM"); when it
// runs across days the dates are included, so a window from one evening to another evening does
// not read as "07:49 PM - 07:49 PM".
const time = (d) => d.toLocaleTimeString([], { hour: '2-digit', minute: '2-digit' });
const day = (d) => d.toLocaleDateString([], { month: 'short', day: 'numeric' });

export const formatPickupWindow = (from, to) => {
  const a = new Date(from);
  const b = new Date(to);
  if (!from || !to || Number.isNaN(a.getTime()) || Number.isNaN(b.getTime())) return 'Flexible';
  if (a.toDateString() === b.toDateString()) return `${time(a)} - ${time(b)}`;
  return `${day(a)}, ${time(a)} - ${day(b)}, ${time(b)}`;
};
