import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:fyptest1/data/app_colors.dart';

class PaymentsPage extends StatefulWidget {
  const PaymentsPage({super.key});

  @override
  State<PaymentsPage> createState() => _PaymentsPageState();
}

class _PaymentsPageState extends State<PaymentsPage> with TickerProviderStateMixin {
  late TabController _tabController;
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  String _selectedFilter = 'All';

  // Sample payment data
  final List<Map<String, dynamic>> payments = [
    {
      'id': 'TXN001',
      'type': 'sent',
      'recipient': 'Sarah Johnson',
      'amount': 85.50,
      'date': DateTime.now().subtract(const Duration(hours: 2)),
      'status': 'completed',
      'category': 'Food & Dining',
      'note': 'Dinner split',
      'avatar': 'S',
    },
    {
      'id': 'TXN002',
      'type': 'received',
      'recipient': 'Mike Chen',
      'amount': 120.00,
      'date': DateTime.now().subtract(const Duration(days: 1)),
      'status': 'completed',
      'category': 'Entertainment',
      'note': 'Movie tickets',
      'avatar': 'M',
    },
    {
      'id': 'TXN003',
      'type': 'sent',
      'recipient': 'Emma Davis',
      'amount': 45.25,
      'date': DateTime.now().subtract(const Duration(days: 2)),
      'status': 'pending',
      'category': 'Transportation',
      'note': 'Uber ride share',
      'avatar': 'E',
    },
    {
      'id': 'TXN004',
      'type': 'received',
      'recipient': 'Alex Rodriguez',
      'amount': 200.00,
      'date': DateTime.now().subtract(const Duration(days: 3)),
      'status': 'completed',
      'category': 'Rent',
      'note': 'Monthly rent split',
      'avatar': 'A',
    },
    {
      'id': 'TXN005',
      'type': 'sent',
      'recipient': 'Lisa Thompson',
      'amount': 67.80,
      'date': DateTime.now().subtract(const Duration(days: 4)),
      'status': 'failed',
      'category': 'Shopping',
      'note': 'Grocery shopping',
      'avatar': 'L',
    },
    {
      'id': 'TXN006',
      'type': 'received',
      'recipient': 'David Wilson',
      'amount': 95.00,
      'date': DateTime.now().subtract(const Duration(days: 5)),
      'status': 'completed',
      'category': 'Utilities',
      'note': 'Electric bill split',
      'avatar': 'D',
    },
  ];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  List<Map<String, dynamic>> get filteredPayments {
    List<Map<String, dynamic>> filtered = payments;

    // Filter by search query
    if (_searchQuery.isNotEmpty) {
      filtered = filtered.where((payment) {
        return payment['recipient'].toLowerCase().contains(_searchQuery.toLowerCase()) ||
               payment['note'].toLowerCase().contains(_searchQuery.toLowerCase()) ||
               payment['category'].toLowerCase().contains(_searchQuery.toLowerCase());
      }).toList();
    }

    // Filter by tab
    final currentTab = _tabController.index;
    if (currentTab == 1) {
      // Sent tab
      filtered = filtered.where((payment) => payment['type'] == 'sent').toList();
    } else if (currentTab == 2) {
      // Received tab
      filtered = filtered.where((payment) => payment['type'] == 'received').toList();
    }

    // Filter by status
    if (_selectedFilter != 'All') {
      filtered = filtered.where((payment) => 
        payment['status'].toLowerCase() == _selectedFilter.toLowerCase()).toList();
    }

    // Sort by date (newest first)
    filtered.sort((a, b) => b['date'].compareTo(a['date']));

    return filtered;
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        gradient: AppColors.getBackgroundGradient(context),
      ),
      child: Column(
        children: [
          // Header
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Payments',
                  style: TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.bold,
                    color: AppColors.getTextPrimaryColor(context),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Track all your transactions',
                  style: TextStyle(
                    fontSize: 16,
                    color: AppColors.getTextSecondaryColor(context),
                  ),
                ),
                const SizedBox(height: 24),

                // Search bar
                Container(
                  decoration: AppColors.getCardDecoration(context),
                  child: TextField(
                    controller: _searchController,
                    onChanged: (value) {
                      setState(() {
                        _searchQuery = value;
                      });
                    },
                    decoration: InputDecoration(
                      hintText: 'Search payments...',
                      hintStyle: TextStyle(
                        color: AppColors.getTextSecondaryColor(context),
                      ),
                      prefixIcon: Icon(
                        CupertinoIcons.search,
                        color: AppColors.primaryPink,
                      ),
                      suffixIcon: _searchQuery.isNotEmpty
                          ? IconButton(
                              icon: Icon(
                                Icons.clear,
                                color: AppColors.getTextSecondaryColor(context),
                              ),
                              onPressed: () {
                                _searchController.clear();
                                setState(() {
                                  _searchQuery = '';
                                });
                              },
                            )
                          : IconButton(
                              icon: Icon(
                                Icons.tune,
                                color: AppColors.primaryPink,
                              ),
                              onPressed: () => _showFilterDialog(context),
                            ),
                      border: InputBorder.none,
                      contentPadding: const EdgeInsets.all(16),
                    ),
                    style: TextStyle(
                      color: AppColors.getTextPrimaryColor(context),
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                // Quick stats
                Row(
                  children: [
                    Expanded(
                      child: _buildStatCard(
                        context,
                        'Total Sent',
                        '\$${payments.where((p) => p['type'] == 'sent' && p['status'] == 'completed').fold<double>(0, (sum, p) => sum + p['amount']).toStringAsFixed(2)}',
                        AppColors.primaryPink,
                        Icons.arrow_upward,
                      ),
                    ),
                    const SizedBox(width: 12),
                   
                  ],
                ),
              ],
            ),
          ),

          // Tab bar
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 16),
            decoration: BoxDecoration(
              color: AppColors.getSurfaceColor(context),
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: AppColors.getShadowColor(context),
                  blurRadius: 4,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: TabBar(
              controller: _tabController,
              indicator: BoxDecoration(
                gradient: AppColors.primaryPinkGradient,
                borderRadius: BorderRadius.circular(12),
              ),
              indicatorSize: TabBarIndicatorSize.tab,
              indicatorPadding: const EdgeInsets.all(4),
              labelColor: Colors.white,
              unselectedLabelColor: AppColors.getTextSecondaryColor(context),
              labelStyle: const TextStyle(fontWeight: FontWeight.bold),
              onTap: (_) => setState(() {}),
              tabs: const [
                Tab(text: 'All'),
                Tab(text: 'Sent'),
                Tab(text: 'Received'),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Payments list
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: filteredPayments.isEmpty
                  ? _buildEmptyState(context)
                  : ListView.builder(
                      itemCount: filteredPayments.length,
                      itemBuilder: (context, index) {
                        final payment = filteredPayments[index];
                        return _buildPaymentCard(context, payment, index);
                      },
                    ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatCard(
    BuildContext context,
    String title,
    String value,
    Color color,
    IconData icon,
  ) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: color.withOpacity(0.3),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Icon(
                icon,
                color: color,
                size: 20,
              ),
              Text(
                title,
                style: TextStyle(
                  fontSize: 12,
                  color: AppColors.getTextSecondaryColor(context),
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            value,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPaymentCard(BuildContext context, Map<String, dynamic> payment, int index) {
    final isReceived = payment['type'] == 'received';
    final statusColor = _getStatusColor(payment['status']);
    
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: AppColors.getCardDecoration(context),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: () => _showPaymentDetails(context, payment),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                // Avatar and direction indicator
                Stack(
                  children: [
                    Container(
                      width: 50,
                      height: 50,
                      decoration: BoxDecoration(
                        color: AppColors.primaryPink.withOpacity(0.2),
                        shape: BoxShape.circle,
                      ),
                      child: Center(
                        child: Text(
                          payment['avatar'],
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: AppColors.primaryPink,
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      bottom: 0,
                      right: 0,
                      child: Container(
                        width: 20,
                        height: 20,
                        decoration: BoxDecoration(
                          color: isReceived ? AppColors.success : AppColors.primaryPink,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: AppColors.getSurfaceColor(context),
                            width: 2,
                          ),
                        ),
                        child: Icon(
                          isReceived ? Icons.arrow_downward : Icons.arrow_upward,
                          size: 12,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(width: 16),

                // Payment info
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            payment['recipient'],
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: AppColors.getTextPrimaryColor(context),
                            ),
                          ),
                         
                        ],
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              payment['note'],
                              style: TextStyle(
                                fontSize: 12,
                                color: AppColors.getTextSecondaryColor(context),
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: statusColor.withOpacity(0.2),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              payment['status'].toUpperCase(),
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                                color: statusColor,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            payment['category'],
                            style: TextStyle(
                              fontSize: 11,
                              color: AppColors.getTextSecondaryColor(context),
                            ),
                          ),
                          Text(
                            _formatDate(payment['date']),
                            style: TextStyle(
                              fontSize: 11,
                              color: AppColors.getTextSecondaryColor(context),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.payment_outlined,
            size: 64,
            color: AppColors.getTextSecondaryColor(context),
          ),
          const SizedBox(height: 16),
          Text(
            _searchQuery.isNotEmpty ? 'No payments found' : 'No payments yet',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: AppColors.getTextSecondaryColor(context),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            _searchQuery.isNotEmpty 
                ? 'Try searching with different keywords'
                : 'Your payment history will appear here',
            style: TextStyle(
              fontSize: 14,
              color: AppColors.getTextSecondaryColor(context),
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Color _getStatusColor(String status) {
    switch (status.toLowerCase()) {
      case 'completed':
        return AppColors.success;
      case 'pending':
        return AppColors.gold;
      case 'failed':
        return AppColors.error;
      default:
        return AppColors.getTextSecondaryColor(context);
    }
  }

  String _formatDate(DateTime date) {
    final now = DateTime.now();
    final difference = now.difference(date);

    if (difference.inDays == 0) {
      if (difference.inHours == 0) {
        return '${difference.inMinutes}m ago';
      }
      return '${difference.inHours}h ago';
    } else if (difference.inDays == 1) {
      return 'Yesterday';
    } else if (difference.inDays < 7) {
      return '${difference.inDays}d ago';
    } else {
      return '${date.day}/${date.month}/${date.year}';
    }
  }

  void _showFilterDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.getSurfaceColor(context),
        title: Text(
          'Filter Payments',
          style: TextStyle(
            color: AppColors.getTextPrimaryColor(context),
            fontWeight: FontWeight.bold,
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Status',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: AppColors.getTextPrimaryColor(context),
              ),
            ),
            const SizedBox(height: 12),
            ...['All', 'Completed', 'Pending', 'Failed'].map((status) {
              return RadioListTile<String>(
                title: Text(
                  status,
                  style: TextStyle(
                    color: AppColors.getTextPrimaryColor(context),
                  ),
                ),
                value: status,
                groupValue: _selectedFilter,
                activeColor: AppColors.primaryPink,
                onChanged: (value) {
                  setState(() {
                    _selectedFilter = value!;
                  });
                  Navigator.pop(context);
                },
                contentPadding: EdgeInsets.zero,
              );
            }).toList(),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(
              'Close',
              style: TextStyle(color: AppColors.primaryPink),
            ),
          ),
        ],
      ),
    );
  }

  void _showPaymentDetails(BuildContext context, Map<String, dynamic> payment) {
    final isReceived = payment['type'] == 'received';
    final statusColor = _getStatusColor(payment['status']);

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) => Container(
        height: MediaQuery.of(context).size.height * 0.7,
        decoration: BoxDecoration(
          color: AppColors.getSurfaceColor(context),
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Handle bar
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.getTextSecondaryColor(context),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              
              // Payment header
              Row(
                children: [
                  Container(
                    width: 60,
                    height: 60,
                    decoration: BoxDecoration(
                      color: AppColors.primaryPink.withOpacity(0.2),
                      shape: BoxShape.circle,
                    ),
                    child: Center(
                      child: Text(
                        payment['avatar'],
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                          color: AppColors.primaryPink,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          payment['recipient'],
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: AppColors.getTextPrimaryColor(context),
                          ),
                        ),
                        Text(
                          '${isReceived ? 'Received from' : 'Sent to'} ${payment['recipient']}',
                          style: TextStyle(
                            color: AppColors.getTextSecondaryColor(context),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              
              // Amount
              Center(
                child: Column(
                  children: [

                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                      decoration: BoxDecoration(
                        color: statusColor.withOpacity(0.2),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        payment['status'].toUpperCase(),
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: statusColor,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 32),
              
              // Payment details
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.getCardColor(context),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Column(
                  children: [
                    _buildDetailRow(context, 'Transaction ID', payment['id']),
                    _buildDetailRow(context, 'Date', _formatDetailDate(payment['date'])),
                    _buildDetailRow(context, 'Category', payment['category']),
                    _buildDetailRow(context, 'Note', payment['note']),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              
              // Action buttons
              if (payment['status'] == 'failed') ...[
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primaryPink,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      padding: const EdgeInsets.all(16),
                    ),
                    onPressed: () {
                      Navigator.pop(context);
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: const Text('Payment retry initiated'),
                          backgroundColor: AppColors.success,
                        ),
                      );
                    },
                    icon: const Icon(Icons.refresh, color: Colors.white),
                    label: const Text('Retry Payment', style: TextStyle(color: Colors.white)),
                  ),
                ),
              ] else ...[
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          side: BorderSide(color: AppColors.primaryPink),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          padding: const EdgeInsets.all(16),
                        ),
                        onPressed: () {
                          Navigator.pop(context);
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: const Text('Receipt downloaded'),
                              backgroundColor: AppColors.success,
                            ),
                          );
                        },
                        icon: Icon(Icons.download, color: AppColors.primaryPink),
                        label: Text(
                          'Receipt',
                          style: TextStyle(color: AppColors.primaryPink),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primaryPink,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          padding: const EdgeInsets.all(16),
                        ),
                        onPressed: () {
                          Navigator.pop(context);
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: const Text('Payment details shared'),
                              backgroundColor: AppColors.success,
                            ),
                          );
                        },
                        icon: const Icon(Icons.share, color: Colors.white),
                        label: const Text('Share', style: TextStyle(color: Colors.white)),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDetailRow(BuildContext context, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              color: AppColors.getTextSecondaryColor(context),
              fontWeight: FontWeight.w500,
            ),
          ),
          Text(
            value,
            style: TextStyle(
              color: AppColors.getTextPrimaryColor(context),
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  String _formatDetailDate(DateTime date) {
    final months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
    ];
    
    return '${date.day} ${months[date.month - 1]} ${date.year}, ${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
  }
}