import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:puliyadis_app/api/attendance_service.dart';

class AttendanceReportScreen extends StatefulWidget {
  const AttendanceReportScreen({super.key});
  @override
  State<AttendanceReportScreen> createState() => _AttendanceReportScreenState();
}

class _AttendanceReportScreenState extends State<AttendanceReportScreen> {
  final AttendanceService _service = AttendanceService();
  bool _isLoading = true;
  List<dynamic> _reportDetails = [];
  Map<String, dynamic> _summaryStats = {
    'present': 0,
    'absent': 0,
    'leave': 0,
    'permission': 0
  };

  String _filterType = 'monthly';
  DateTime _selectedDate = DateTime.now();

  @override
  void initState() {
    super.initState();
    _loadReport();
  }

  Future<void> _loadReport() async {
    setState(() => _isLoading = true);
    try {
      final data = await _service.fetchReport(
          filterType: _filterType, date: _selectedDate);
      if (mounted) {
        setState(() {
          _summaryStats = data['summary'];
          _reportDetails = data['details'];
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text("Error loading report: $e")));
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDesktop = MediaQuery.of(context).size.width > 800;

    return Scaffold(
      backgroundColor: const Color(0xFFF4F7F9),
      body: Column(
        children: [
          _buildHeader(),
          _buildFilterBar(isDesktop),
          _buildStatsBar(),
          Expanded(
              child: _isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : _buildReportList()),
        ],
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
      padding: const EdgeInsets.all(24),
      color: Colors.white,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          const Text("Attendance Report",
              style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF0D47A1))),
          ElevatedButton.icon(
            onPressed: () {},
            icon: const Icon(Icons.download, size: 18),
            label: const Text("Export"),
            style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF0D47A1),
                foregroundColor: Colors.white),
          )
        ],
      ),
    );
  }

  Widget _buildFilterBar(bool isDesktop) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
      color: Colors.white,
      child: isDesktop
          ? Row(
              children: _filterWidgets(),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: _filterWidgets(),
            ),
    );
  }

  List<Widget> _filterWidgets() {
    return [
      ToggleButtons(
        isSelected: [
          _filterType == 'daily',
          _filterType == 'weekly',
          _filterType == 'monthly'
        ],
        onPressed: (index) {
          setState(() {
            if (index == 0)
              _filterType = 'daily';
            else if (index == 1)
              _filterType = 'weekly';
            else
              _filterType = 'monthly';
            _loadReport();
          });
        },
        borderRadius: BorderRadius.circular(8),
        children: const [
          Padding(
              padding: EdgeInsets.symmetric(horizontal: 16),
              child: Text("Daily")),
          Padding(
              padding: EdgeInsets.symmetric(horizontal: 16),
              child: Text("Weekly")),
          Padding(
              padding: EdgeInsets.symmetric(horizontal: 16),
              child: Text("Monthly")),
        ],
      ),
      const Spacer(),
      InkWell(
        onTap: () async {
          final picked = await showDatePicker(
              context: context,
              initialDate: _selectedDate,
              firstDate: DateTime(2020),
              lastDate: DateTime.now());
          if (picked != null) {
            setState(() => _selectedDate = picked);
            _loadReport();
          }
        },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
              border: Border.all(color: Colors.grey.shade300),
              borderRadius: BorderRadius.circular(8)),
          child: Row(children: [
            const Icon(Icons.calendar_today, size: 18, color: Colors.grey),
            const SizedBox(width: 8),
            Text(DateFormat('MMMM d, yyyy').format(_selectedDate)),
          ]),
        ),
      ),
    ];
  }

  Widget _buildStatsBar() => Padding(
        padding: const EdgeInsets.all(24),
        child: Row(children: [
          _buildStatCard("TOTAL PRESENT", _summaryStats['present'],
              Colors.green, Icons.check_circle),
          const SizedBox(width: 16),
          _buildStatCard("TOTAL ABSENT", _summaryStats['absent'], Colors.red,
              Icons.cancel),
          const SizedBox(width: 16),
          _buildStatCard("TOTAL LEAVES", _summaryStats['leave'], Colors.orange,
              Icons.beach_access),
          const SizedBox(width: 16),
          _buildStatCard("TOTAL PERMISSION", _summaryStats['permission'],
              Colors.blue, Icons.directions_run),
        ]),
      );

  Widget _buildStatCard(
          String title, dynamic count, Color color, IconData icon) =>
      Expanded(
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
              color: Colors.white, borderRadius: BorderRadius.circular(16)),
          child: Row(children: [
            Icon(icon, color: color),
            const SizedBox(width: 12),
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(count.toString(),
                  style: TextStyle(
                      fontSize: 20, fontWeight: FontWeight.bold, color: color)),
              Text(title,
                  style: const TextStyle(fontSize: 10, color: Colors.grey)),
            ])
          ]),
        ),
      );

  Widget _buildReportList() {
    if (_reportDetails.isEmpty)
      return Center(
          child: Text("No records for this period.",
              style: TextStyle(color: Colors.grey.shade600)));
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
      itemCount: _reportDetails.length,
      itemBuilder: (context, index) =>
          _buildEmployeeAccordion(_reportDetails[index]),
    );
  }

  Widget _buildEmployeeAccordion(Map<String, dynamic> data) {
    List<dynamic> logs = data['logs'];
    return Card(
      elevation: 1,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      clipBehavior: Clip.antiAlias,
      child: ExpansionTile(
        tilePadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
        leading: CircleAvatar(child: Text(data['name'][0])),
        title: Text(data['name'],
            style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Wrap(spacing: 8, runSpacing: 4, children: [
          _miniBadge("${data['present_count']} Present", Colors.green),
          _miniBadge("${data['absent_count']} Absent", Colors.red),
          if (data['leave_count'] > 0)
            _miniBadge("${data['leave_count']} Leave", Colors.orange),
          if (data['permission_count'] > 0)
            _miniBadge("${data['permission_count']} Perm.", Colors.blue),
        ]),
        children: logs.isEmpty
            ? [
                const ListTile(
                    title: Center(child: Text("No logs in this period")))
              ]
            : [_buildDesktopLogsTable(logs)],
      ),
    );
  }

  Widget _miniBadge(String text, Color color) => Chip(
        label: Text(text),
        labelStyle:
            TextStyle(color: color, fontSize: 10, fontWeight: FontWeight.bold),
        backgroundColor: color.withAlpha(30),
        visualDensity: VisualDensity.compact,
        side: BorderSide.none,
      );

  Widget _buildDesktopLogsTable(List<dynamic> logs) {
    return Container(
      width: double.infinity,
      color: Colors.grey.shade50,
      child: DataTable(
        headingRowHeight: 40,
        dataRowMinHeight: 40,
        dataRowMaxHeight: 60,
        headingRowColor: MaterialStateProperty.all(Colors.grey.shade100),
        columns: const [
          DataColumn(label: Text('Date')),
          DataColumn(label: Text('Status')),
          DataColumn(label: Text('Reason / Remarks')),
          DataColumn(label: Text('Duration')),
        ],
        rows: logs.map((log) {
          return DataRow(cells: [
            DataCell(Text(log['date'])),
            DataCell(_statusChip(log['status'])),
            DataCell(Text(log['remarks'] ?? '-')),
            DataCell(Text(log['duration'] ?? '-')),
          ]);
        }).toList(),
      ),
    );
  }

  Widget _statusChip(String status) {
    Color color;
    switch (status) {
      case 'present':
        color = Colors.green;
        break;
      case 'absent':
        color = Colors.red;
        break;
      case 'leave':
        color = Colors.orange;
        break;
      case 'permission':
        color = Colors.blue;
        break;
      default:
        color = Colors.grey;
    }
    return Chip(
        label: Text(status.toUpperCase()),
        labelStyle: const TextStyle(color: Colors.white, fontSize: 9),
        backgroundColor: color,
        visualDensity: VisualDensity.compact);
  }
}
