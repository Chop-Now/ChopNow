import React, { useState, useEffect, useCallback } from 'react';
import {
  Search,
  ListFilter,
  X,
  MapPin,
  Phone,
  Mail,
  FileText,
  Calendar,
  AlertCircle,
  CheckCircle2,
  XCircle,
  Loader2,
  ChevronRight,
  Bike,
  Car,
  ShieldAlert,
  UserCheck,
  Eye,
  ArrowDownUp,
} from '../icons';
import { userService } from '../../services';
import RiderProfile from '../components/profile/RiderProfile';
import toast from 'react-hot-toast';

// Details Modal Component
const Riders = ({ defaultStatus = 'all' }) => {
  const [riders, setRiders] = useState([]);
  const [totalRiders, setTotalRiders] = useState(0);
  const [currentPage, setCurrentPage] = useState(1);
  const [totalPages, setTotalPages] = useState(1);
  const [loading, setLoading] = useState(true);

  // Filters
  const [search, setSearch] = useState('');
  const [statusFilter, setStatusFilter] = useState(defaultStatus);
  const [selectedRider, setSelectedRider] = useState(null);

  const fetchRidersList = useCallback(async () => {
    try {
      setLoading(true);
      const data = await userService.getRiders({
        page: currentPage,
        limit: 10,
        status: statusFilter,
      });

      if (data?.success) {
        setRiders(data.riders);
        setTotalRiders(data.total);
        setTotalPages(data.totalPages);
      }
    } catch (err) {
      console.error('Error fetching riders:', err);
      toast.error('Failed to load riders list');
    } finally {
      setLoading(false);
    }
  }, [currentPage, statusFilter]);

  useEffect(() => {
    setStatusFilter(defaultStatus);
    setCurrentPage(1);
  }, [defaultStatus]);

  useEffect(() => {
    fetchRidersList();
  }, [fetchRidersList]);

  const filteredRiders = riders.filter((rider) => {
    const query = search.toLowerCase();
    const fullName = `${rider.firstName} ${rider.lastName}`.toLowerCase();
    return (
      fullName.includes(query) ||
      rider.email.toLowerCase().includes(query) ||
      (rider.phone && rider.phone.includes(query)) ||
      (rider.riderDetails?.phone && rider.riderDetails.phone.includes(query))
    );
  });

  // A rider opens as a full page (RiderProfile), not a pop-up.
  if (selectedRider) {
    return (
      <RiderProfile
        rider={selectedRider}
        onBack={() => setSelectedRider(null)}
        onChanged={fetchRidersList}
      />
    );
  }

  return (
    <div className="space-y-6">
      {/* Top Banner Header */}
      <div className="flex flex-col sm:flex-row justify-between items-start sm:items-center gap-4">
        <div>
          <h1 className="text-2xl font-black text-slate-800 dark:text-white">
            Rider Approvals & Partners
          </h1>
          <p className="text-xs text-slate-500 dark:text-slate-400 mt-1">
            Review applicant documentation, verify vehicle details, and manage active logistics
            partners.
          </p>
        </div>
      </div>

      {/* Overview Cards */}
      <div className="grid grid-cols-2 sm:grid-cols-4 gap-3 sm:gap-4">
        <div className="bg-white dark:bg-slate-900 border border-black/[0.06] dark:border-slate-800 rounded-xl p-3 sm:p-5 shadow-sm">
          <p className="text-xs text-slate-500 dark:text-slate-500 font-semibold uppercase tracking-wider">
            Total Applicant Entries
          </p>
          <p className="text-2xl font-black text-slate-900 dark:text-white mt-1">{totalRiders}</p>
        </div>
        <div className="bg-white dark:bg-slate-900 border border-black/[0.06] dark:border-slate-800 rounded-xl p-3 sm:p-5 shadow-sm border-l-amber-500 border-l-4">
          <p className="text-xs text-slate-500 dark:text-slate-500 font-semibold uppercase tracking-wider">
            Pending Review
          </p>
          <p className="text-2xl font-black text-amber-600 dark:text-amber-500 mt-1">
            {loading ? (
              <Loader2 className="w-5 h-5 animate-spin" />
            ) : (
              riders.filter((r) => r.riderStatus === 'pending').length
            )}
          </p>
        </div>
        <div className="bg-white dark:bg-slate-900 border border-black/[0.06] dark:border-slate-800 rounded-xl p-3 sm:p-5 shadow-sm border-l-green-500 border-l-4">
          <p className="text-xs text-slate-500 dark:text-slate-500 font-semibold uppercase tracking-wider">
            Active Approved Riders
          </p>
          <p className="text-2xl font-black text-green-600 dark:text-green-500 mt-1">
            {loading ? (
              <Loader2 className="w-5 h-5 animate-spin" />
            ) : (
              riders.filter((r) => r.riderStatus === 'approved').length
            )}
          </p>
        </div>
        <div className="bg-white dark:bg-slate-900 border border-black/[0.06] dark:border-slate-800 rounded-xl p-3 sm:p-5 shadow-sm border-l-rose-500 border-l-4">
          <p className="text-xs text-slate-500 dark:text-slate-500 font-semibold uppercase tracking-wider">
            Rejected Entries
          </p>
          <p className="text-2xl font-black text-rose-600 dark:text-rose-500 mt-1">
            {loading ? (
              <Loader2 className="w-5 h-5 animate-spin" />
            ) : (
              riders.filter((r) => r.riderStatus === 'rejected').length
            )}
          </p>
        </div>
      </div>

      {/* Main Filter & Table Area */}
      <div className="bg-white dark:bg-slate-900 border border-black/[0.06] dark:border-slate-800 rounded-xl overflow-hidden shadow-sm">
        {/* Controls Bar */}
        <div className="p-4 border-b border-black/[0.06] dark:border-slate-800 flex flex-col sm:flex-row items-center justify-between gap-4">
          <div className="relative w-full sm:max-w-xs">
            <Search className="w-4 h-4 text-slate-500 absolute left-3.5 top-1/2 -translate-y-1/2" />
            <input
              type="text"
              placeholder="Search rider name, phone or email..."
              value={search}
              onChange={(e) => setSearch(e.target.value)}
              className="w-full pl-10 pr-4 py-2 text-xs bg-slate-50 dark:bg-slate-800/50 border border-slate-200 dark:border-slate-700 rounded-xl outline-none focus:ring-2 focus:ring-green-500/20 focus:border-green-600 dark:text-white"
            />
          </div>

          <div className="flex items-center gap-3 shrink-0">
            <div className="flex items-center gap-1">
              <ListFilter className="w-3.5 h-3.5 text-slate-500" />
              <span className="text-xs font-semibold uppercase text-slate-500 tracking-wider">
                Status:
              </span>
            </div>
            <select
              value={statusFilter}
              onChange={(e) => {
                setStatusFilter(e.target.value);
                setCurrentPage(1);
              }}
              className="px-3 py-1.5 bg-slate-50 dark:bg-slate-800 border border-slate-200 dark:border-slate-700 rounded-lg text-xs font-semibold outline-none text-slate-700 dark:text-slate-300"
            >
              <option value="all">All Applicants</option>
              <option value="pending">Pending</option>
              <option value="approved">Approved</option>
              <option value="rejected">Rejected</option>
            </select>
          </div>
        </div>

        {/* Table Area */}
        {loading ? (
          <div className="py-20 text-center">
            <Loader2 className="w-8 h-8 animate-spin text-green-500 mx-auto mb-3" />
            <p className="text-xs text-slate-500">Loading riders database...</p>
          </div>
        ) : filteredRiders.length === 0 ? (
          <div className="py-20 text-center text-slate-500">
            <AlertCircle className="w-10 h-10 mx-auto mb-3 opacity-40" />
            <p className="text-xs">No rider records found matching your filters</p>
          </div>
        ) : (
          <div className="overflow-x-auto">
            <table className="w-full text-left border-collapse">
              <thead>
                <tr className="bg-slate-50 dark:bg-slate-800/40 text-xs font-semibold text-slate-500 dark:text-slate-500 uppercase border-b border-black/[0.06] dark:border-slate-800">
                  <th className="p-4">Name</th>
                  <th className="p-4">Contact Info</th>
                  <th className="p-4">Vehicle Type</th>
                  <th className="p-4">Applied Date</th>
                  <th className="p-4">Status</th>
                  <th className="p-4 text-right">Actions</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-slate-100 dark:divide-slate-800">
                {filteredRiders.map((rider) => (
                  <tr
                    key={rider._id}
                    className="hover:bg-slate-50/50 dark:hover:bg-slate-800/10 text-xs"
                  >
                    <td className="p-4 font-semibold text-slate-800 dark:text-slate-100">
                      {rider.firstName} {rider.lastName}
                    </td>
                    <td className="p-4 space-y-0.5 text-slate-600 dark:text-slate-400">
                      <div className="font-semibold">{rider.email}</div>
                      <div className="text-xs text-slate-500">
                        {rider.riderDetails?.phone || rider.phone || 'N/A'}
                      </div>
                    </td>
                    <td className="p-4 capitalize text-slate-700 dark:text-slate-300">
                      <div className="flex items-center gap-1.5">
                        {rider.riderDetails?.vehicleType === 'car' ? (
                          <Car className="w-4 h-4 text-slate-500" />
                        ) : (
                          <Bike className="w-4 h-4 text-slate-500" />
                        )}
                        <span>{rider.riderDetails?.vehicleType || 'N/A'}</span>
                      </div>
                    </td>
                    <td className="p-4 text-slate-500">
                      {rider.riderDetails?.appliedAt
                        ? new Date(rider.riderDetails.appliedAt).toLocaleDateString()
                        : new Date(rider.createdAt).toLocaleDateString()}
                    </td>
                    <td className="p-4">
                      <span
                        className={`inline-flex px-2 py-0.5 rounded-full text-xs font-bold uppercase tracking-wider border ${
                          rider.riderStatus === 'approved'
                            ? 'bg-green-50 text-green-700 border-green-200 dark:bg-green-950/20 dark:text-green-400'
                            : rider.riderStatus === 'pending'
                              ? 'bg-amber-50 text-amber-700 border-amber-200 dark:bg-amber-950/20 dark:text-amber-400'
                              : 'bg-rose-50 text-rose-700 border-rose-200 dark:bg-rose-950/20 dark:text-rose-400'
                        }`}
                      >
                        {rider.riderStatus}
                      </span>
                    </td>
                    <td className="p-4 text-right">
                      <button
                        onClick={() => setSelectedRider(rider)}
                        className="py-1 px-3 bg-slate-100 hover:bg-slate-200 dark:bg-slate-800 dark:hover:bg-slate-700 text-slate-800 dark:text-slate-300 rounded-lg font-semibold text-xs transition-colors cursor-pointer flex items-center gap-1.5 ml-auto"
                      >
                        <Eye className="w-3.5 h-3.5" />
                        Review
                      </button>
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        )}

        {/* Pagination Row */}
        {totalPages > 1 && (
          <div className="p-4 border-t border-black/[0.06] dark:border-slate-800 flex items-center justify-between">
            <span className="text-xs text-slate-500 dark:text-slate-500 font-semibold uppercase">
              Page {currentPage} of {totalPages}
            </span>
            <div className="flex gap-2">
              <button
                disabled={currentPage === 1}
                onClick={() => setCurrentPage((prev) => Math.max(prev - 1, 1))}
                className="py-1 px-3 bg-slate-100 hover:bg-slate-200 disabled:opacity-50 text-slate-800 rounded-lg font-semibold text-xs cursor-pointer"
              >
                Previous
              </button>
              <button
                disabled={currentPage === totalPages}
                onClick={() => setCurrentPage((prev) => Math.min(prev + 1, totalPages))}
                className="py-1 px-3 bg-slate-100 hover:bg-slate-200 disabled:opacity-50 text-slate-800 rounded-lg font-semibold text-xs cursor-pointer"
              >
                Next
              </button>
            </div>
          </div>
        )}
      </div>
    </div>
  );
};

export default Riders;
