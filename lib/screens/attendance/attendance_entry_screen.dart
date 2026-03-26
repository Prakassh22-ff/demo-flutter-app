import 'dart:async';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:puliyadis_app/api/attendance_service.dart';

class AttendanceEntryScreen extends StatefulWidget {
  const AttendanceEntryScreen({super.key});
  @override
  State<AttendanceEntryScreen> createState() => _AttendanceEntryScreenState();
}

class _AttendanceEntryScreenState extends State<AttendanceEntryScreen> {
  final AttendanceService _service = AttendanceService();
  bool _isLoading = true;
  bool _isSubmitted = false;
  List<dynamic> _employees = [];
  Map<int, Map<String, dynamic>> _attendanceMap = {};
  Map<String, dynamic> _stats = {
    'present': 0,
    'absent': 0,
    'leave': 0,
    'permission': 0
  };
  late Timer _timer;
  String _timeString = "";

  // For Search
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = "";

  @override
  void initState() {
    super.initState();
    _timeString = _formatDateTime(DateTime.now());
    _timer =
        Timer.periodic(const Duration(seconds: 1), (Timer t) => _getTime());
    _searchController.addListener(() =>
        setState(() => _searchQuery = _searchController.text.toLowerCase()));
    _loadData();
  }

  @override
  void dispose() {
    _timer.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _getTime() {
    if (mounted) setState(() => _timeString = _formatDateTime(DateTime.now()));
  }

  String _formatDateTime(DateTime dateTime) =>
      DateFormat('hh:mm:ss a').format(dateTime);

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    try {
      final employees = await _service.fetchOutletEmployees();
      final stats = await _service.fetchDashboardStats();
      final todayAttendance = await _service.fetchTodayAttendance();

      if (mounted) {
        setState(() {
          _employees = employees;
          _stats = stats;
          if (todayAttendance.isNotEmpty) {
            _isSubmitted = true;
            for (var record in todayAttendance) {
              int empId = int.parse(record['employee_id'].toString());
              _attendanceMap[empId] = {
                'status': record['status'],
                'remarks': record['remarks'],
                'permission_duration_hours': record['permission_duration_hours']
              };
            }
          } else {
            _isSubmitted = false;
            for (var emp in employees) {
              int empId = int.parse(emp['id'].toString());
              _attendanceMap[empId] = {'status': 'present'};
            }
          }
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _showReasonDialog(int empId, String status) {
    final remarksCtrl = TextEditingController(
        text: _attendanceMap[empId]?['remarks']?.toString() ?? '');
    final durationCtrl = TextEditingController(
        text: _attendanceMap[empId]?['permission_duration_hours']?.toString() ??
            '');

    showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
              title: Text("Reason for ${status.toUpperCase()}"),
              content: Column(mainAxisSize: MainAxisSize.min, children: [
                if (status == 'permission')
                  TextFormField(
                    controller: durationCtrl,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(
                        labelText: "Duration (hours)",
                        border: OutlineInputBorder()),
                  ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: remarksCtrl,
                  decoration: const InputDecoration(
                      labelText: "Reason / Remarks (Optional)",
                      border: OutlineInputBorder()),
                  maxLines: 2,
                ),
              ]),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: const Text("Cancel")),
                ElevatedButton(
                  onPressed: () {
                    setState(() {
                      _attendanceMap[empId] = {
                        'status': status,
                        'remarks': remarksCtrl.text,
                        'permission_duration_hours':
                            double.tryParse(durationCtrl.text),
                      };
                    });
                    Navigator.pop(ctx);
                  },
                  child: const Text("Set"),
                )
              ],
            ));
  }

  void _confirmAndSave() {
    int present =
        _attendanceMap.values.where((v) => v['status'] == 'present').length;
    int absent =
        _attendanceMap.values.where((v) => v['status'] == 'absent').length;
    int leave =
        _attendanceMap.values.where((v) => v['status'] == 'leave').length;
    int permission =
        _attendanceMap.values.where((v) => v['status'] == 'permission').length;

    showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16)),
              title: const Row(children: [
                Icon(Icons.warning_amber_rounded, color: Colors.orange),
                SizedBox(width: 8),
                Text("Confirm Attendance")
              ]),
              content: Column(mainAxisSize: MainAxisSize.min, children: [
                const Text(
                    "This will lock attendance for today. Are you sure?"),
                const SizedBox(height: 16),
                _buildDialogRow("Present", present, Colors.green),
                _buildDialogRow("Absent", absent, Colors.red),
                _buildDialogRow("On Leave", leave, Colors.orange),
                if (permission > 0)
                  _buildDialogRow("Permission", permission, Colors.blue),
              ]),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: const Text("Cancel")),
                ElevatedButton(
                    onPressed: () {
                      Navigator.pop(ctx);
                      _submitAttendance();
                    },
                    child: const Text("Confirm")),
              ],
            ));
  }

  Widget _buildDialogRow(String label, int count, Color color) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child:
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Text(label, style: const TextStyle(fontWeight: FontWeight.bold)),
          Text(count.toString(),
              style: TextStyle(color: color, fontWeight: FontWeight.bold)),
        ]),
      );

  Future<void> _submitAttendance() async {
    setState(() => _isLoading = true);
    final payload = _attendanceMap.entries
        .map((e) => {'employee_id': e.key, ...e.value})
        .toList();
    try {
      await _service.submitAttendance(
          payload, DateFormat('yyyy-MM-dd').format(DateTime.now()));
      await _loadData();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text("Attendance Locked for Today!"),
            backgroundColor: Colors.green));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text("Error: ${e.toString()}"),
            backgroundColor: Colors.red));
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final filteredEmployees = _employees.where((emp) {
      return emp['name'].toString().toLowerCase().contains(_searchQuery);
    }).toList();

    return Scaffold(
      backgroundColor: const Color(0xFFF4F7F9),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                _buildHeader(),
                _buildStatsBar(),
                if (_isSubmitted)
                  _buildLockedBanner(), // <-- This line was causing the error
                _buildSearchBar(),
                Expanded(child: _buildEmployeeGrid(filteredEmployees)),
              ],
            ),
      floatingActionButton: _isSubmitted
          ? null
          : FloatingActionButton.extended(
              onPressed: _confirmAndSave,
              backgroundColor: const Color(0xFF0D47A1),
              label: const Text("Save Attendance",
                  style: TextStyle(
                      color: Colors.white, fontWeight: FontWeight.bold)),
              icon: const Icon(Icons.save, color: Colors.white),
            ),
    );
  }

  // --- THIS IS THE MISSING WIDGET ---
  Widget _buildLockedBanner() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
          color: Colors.green.shade50,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: Colors.green.shade200)),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.lock, color: Colors.green.shade700, size: 18),
          const SizedBox(width: 8),
          Text("Attendance for today has been submitted and locked.",
              style: TextStyle(
                  color: Colors.green.shade800, fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }

  Widget _buildSearchBar() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
      child: TextField(
        controller: _searchController,
        decoration: InputDecoration(
          hintText: "Search Employee Name...",
          prefixIcon: const Icon(Icons.search, color: Color(0xFF0D47A1)),
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide.none),
        ),
      ),
    );
  }

  Widget _buildHeader() => Container(
        padding: const EdgeInsets.all(24),
        color: Colors.white,
        child:
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text("Daily Attendance",
                style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF0D47A1))),
            Text(DateFormat('EEEE, MMMM d, yyyy').format(DateTime.now()),
                style: const TextStyle(color: Colors.grey)),
          ]),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(
                color: Colors.blue.shade50,
                borderRadius: BorderRadius.circular(8)),
            child: Text(_timeString,
                style: const TextStyle(
                    fontWeight: FontWeight.bold, color: Color(0xFF0D47A1))),
          )
        ]),
      );

  Widget _buildStatsBar() => Padding(
        padding: const EdgeInsets.all(24),
        child: Row(children: [
          _buildStatCard(
              "PRESENT", _stats['present'], Colors.green, Icons.check_circle),
          const SizedBox(width: 16),
          _buildStatCard("ABSENT", _stats['absent'], Colors.red, Icons.cancel),
          const SizedBox(width: 16),
          _buildStatCard(
              "ON LEAVE", _stats['leave'], Colors.orange, Icons.beach_access),
          const SizedBox(width: 16),
          _buildStatCard("PERMISSION", _stats['permission'], Colors.blue,
              Icons.directions_run),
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

  Widget _buildEmployeeGrid(List<dynamic> employeesToDisplay) {
    if (employeesToDisplay.isEmpty) {
      return const Center(child: Text("No employees match your search."));
    }
    return GridView.builder(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 80),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: MediaQuery.of(context).size.width > 1200 ? 5 : 4,
        childAspectRatio: 0.9,
        crossAxisSpacing: 16,
        mainAxisSpacing: 16,
      ),
      itemCount: employeesToDisplay.length,
      itemBuilder: (context, index) {
        final emp = employeesToDisplay[index];
        final empId = int.parse(emp['id'].toString());
        final attendance = _attendanceMap[empId] ?? {};
        final status = attendance['status'] ?? 'present';

        return TweenAnimationBuilder(
          tween: Tween<double>(begin: 0.9, end: 1.0),
          duration: Duration(milliseconds: 300 + (index * 50)),
          curve: Curves.easeOutBack,
          builder: (context, double val, child) =>
              Transform.scale(scale: val, child: child),
          child: _buildEmployeeCard(emp, empId, status),
        );
      },
    );
  }

  Widget _buildEmployeeCard(dynamic emp, int empId, String status) {
    Color borderColor;
    switch (status) {
      case 'present':
        borderColor = Colors.green.shade300;
        break;
      case 'absent':
        borderColor = Colors.red.shade300;
        break;
      case 'leave':
        borderColor = Colors.orange.shade300;
        break;
      case 'permission':
        borderColor = Colors.blue.shade300;
        break;
      default:
        borderColor = Colors.grey.shade300;
    }

    return Card(
      elevation: _isSubmitted ? 0.5 : 2,
      color: _isSubmitted ? Colors.grey.shade50 : Colors.white,
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: borderColor, width: 2)),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          CircleAvatar(
            radius: 30,
            backgroundColor:
                _isSubmitted ? Colors.grey.shade200 : Colors.blue.shade50,
            child: Text(emp['name'][0].toUpperCase(),
                style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: _isSubmitted ? Colors.grey : Colors.blue)),
          ),
          const SizedBox(height: 12),
          Text(emp['name'],
              style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: _isSubmitted ? Colors.grey.shade700 : Colors.black),
              textAlign: TextAlign.center),
          Text(emp['designation']?['name'] ?? 'Staff',
              style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _statusIcon(empId, 'present', Icons.check_circle, Colors.green),
              _statusIcon(empId, 'absent', Icons.cancel, Colors.red),
              _statusIcon(empId, 'leave', Icons.beach_access, Colors.orange),
              _statusIcon(
                  empId, 'permission', Icons.directions_run, Colors.blue),
            ],
          )
        ],
      ),
    );
  }

  Widget _statusIcon(
      int empId, String targetStatus, IconData icon, Color color) {
    bool isSelected = _attendanceMap[empId]?['status'] == targetStatus;
    return IconButton(
      tooltip: targetStatus.toUpperCase(),
      icon: Icon(icon,
          color: isSelected ? color : Colors.grey.shade300,
          size: isSelected ? 28 : 22),
      onPressed: _isSubmitted
          ? null
          : () {
              if (targetStatus == 'present') {
                setState(() => _attendanceMap[empId] = {'status': 'present'});
              } else {
                _showReasonDialog(empId, targetStatus);
              }
            },
    );
  }
}
