import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:school_admin_panel/widgets/loading_widget.dart';
import '../models/class_model.dart';
import '../models/plan.dart';
import '../models/student.dart';
import '../services/firestore_service.dart';
import '../services/theme_service.dart';
import '../router/app_router.dart';
import '../widgets/app_drawer.dart';

class AddEditClassPage extends StatefulWidget {
  final String schoolId;
  final ThemeService themeService;
  final FirestoreService firestoreService;
  final ClassModel? classModel;

  const AddEditClassPage({
    super.key,
    required this.schoolId,
    required this.themeService,
    required this.firestoreService,
    this.classModel,
  });

  @override
  State<AddEditClassPage> createState() => _AddEditClassPageState();
}

class _AddEditClassPageState extends State<AddEditClassPage> {
  final _formKey = GlobalKey<FormState>();
  final _classNameController = TextEditingController();
  final _classNumberController = TextEditingController();
  final _assignedTeacherController = TextEditingController();
  final _maxStudentsController = TextEditingController();
  final _startTimeController = TextEditingController();
  final _endTimeController = TextEditingController();
  final _durationController = TextEditingController();

  bool _isLoading = false;
  bool _isUnlocked = false;
  bool _isActive = true;
  String? _selectedPlanId;

  @override
  void initState() {
    super.initState();
    if (widget.classModel != null) {
      _classNameController.text = widget.classModel!.className;
      _classNumberController.text = widget.classModel!.classNumber.toString();
      _assignedTeacherController.text =
          widget.classModel!.assignedTeacherId ?? '';
      _maxStudentsController.text =
          widget.classModel!.maxStudents.toString();
      _isUnlocked = widget.classModel!.isUnlocked;
      _isActive = widget.classModel!.isActive;
      _startTimeController.text = widget.classModel!.startTime ?? '';
      _endTimeController.text = widget.classModel!.endTime ?? '';
      _durationController.text = widget.classModel!.durationMinutes?.toString() ?? '';
      _selectedPlanId = widget.classModel!.linkedPlanId;
    }
  }


  @override
  void dispose() {
    _classNameController.dispose();
    _classNumberController.dispose();
    _assignedTeacherController.dispose();
    _maxStudentsController.dispose();
    _startTimeController.dispose();
    _endTimeController.dispose();
    _durationController.dispose();
    super.dispose();
  }

  Future<void> _saveClass() async {
    if (_formKey.currentState!.validate()) {
      setState(() {
        _isLoading = true;
      });

      try {
        final classId = widget.classModel?.classId ??
            DateTime.now().millisecondsSinceEpoch.toString();

        // Calculate current students count
        int currentStudentsCount = 0;
        if (widget.classModel != null) {
          try {
            final students = await widget.firestoreService
                .getStudentsByClass(widget.schoolId, classId)
                .first;
            currentStudentsCount = students.length;
          } catch (e) {
            currentStudentsCount = widget.classModel!.currentStudents;
          }
        }

        final classModel = ClassModel(
          classId: classId,
          className: _classNameController.text.trim(),
          classNumber: int.tryParse(_classNumberController.text) ?? 0,
          assignedTeacherId: _assignedTeacherController.text.trim().isEmpty
              ? null
              : _assignedTeacherController.text.trim(),
          isUnlocked: _isUnlocked,
          isActive: _isActive,
          maxStudents: int.tryParse(_maxStudentsController.text) ?? 0,
          currentStudents: currentStudentsCount,
          topics: widget.classModel?.topics ?? {},
          activeSessions: widget.classModel?.activeSessions ?? {},
          startTime: _startTimeController.text.trim().isEmpty
              ? null
              : _startTimeController.text.trim(),
          endTime: _endTimeController.text.trim().isEmpty
              ? null
              : _endTimeController.text.trim(),
          durationMinutes: _durationController.text.trim().isEmpty
              ? null
              : int.tryParse(_durationController.text.trim()),
          linkedPlanId: _selectedPlanId,
        );

        if (widget.classModel == null) {
          await widget.firestoreService.createClass(widget.schoolId, classModel);
        } else {
          await widget.firestoreService.updateClass(
            widget.schoolId,
            classId,
            classModel.toMap(),
          );
        }

        if (mounted) {
          context.pop(context);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                widget.classModel == null
                    ? 'Class added successfully'
                    : 'Class updated successfully',
              ),
              backgroundColor: Colors.green,
            ),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Error: $e'),
              backgroundColor: Colors.red,
            ),
          );
        }
      } finally {
        if (mounted) {
          setState(() {
            _isLoading = false;
          });
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.classModel == null ? 'Add Class' : 'Edit Class'),
        backgroundColor: widget.themeService.primaryColor,
        foregroundColor: Colors.white,
      ),
      drawer: AppDrawer(
        schoolId: widget.schoolId,
        themeService: widget.themeService,
        currentRoute: AppRouter.classes,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                controller: _classNameController,
                decoration: const InputDecoration(
                  labelText: 'Class Name *',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.class_),
                ),
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Please enter class name';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _classNumberController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Class Number *',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.numbers),
                ),
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Please enter class number';
                  }
                  if (int.tryParse(value) == null) {
                    return 'Please enter a valid number';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _assignedTeacherController,
                decoration: const InputDecoration(
                  labelText: 'Assigned Teacher ID',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.person),
                ),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _maxStudentsController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Max Students *',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.people),
                ),
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Please enter max students';
                  }
                  if (int.tryParse(value) == null) {
                    return 'Please enter a valid number';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),
              
              // Current Students Count Display
              if (widget.classModel != null)
                StreamBuilder<List<Student>>(
                  stream: widget.firestoreService
                      .getStudentsByClass(widget.schoolId, widget.classModel!.classId),
                  builder: (context, snapshot) {
                    final currentCount = snapshot.data?.length ?? widget.classModel!.currentStudents;
                    return Card(
                      color: widget.themeService.primaryColor.withValues(alpha: 0.1),
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Row(
                          children: [
                            Icon(
                              Icons.people_outline,
                              color: widget.themeService.primaryColor,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Current Students',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: Colors.grey.shade600,
                                    ),
                                  ),
                                  Text(
                                    '$currentCount students enrolled',
                                    style: TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.bold,
                                      color: widget.themeService.primaryColor,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              if (widget.classModel != null) const SizedBox(height: 16),
              
              // Plan/Package Selection
              FutureBuilder<List<Plan>>(
                future: widget.firestoreService.getAllPlans(),
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Center(
                          child: LoadingWidget(
                            color: widget.themeService.primaryColor,
                          ),
                        ),
                      ),
                    );
                  }
                  
                  final plans = snapshot.data ?? [];
                  
                  return DropdownButtonFormField<String>(
                    initialValue: _selectedPlanId,
                    decoration: const InputDecoration(
                      labelText: 'Link to Plan/Package',
                      hintText: 'Select a plan (optional)',
                      border: OutlineInputBorder(),
                      prefixIcon: Icon(Icons.card_membership),
                    ),
                    items: [
                      const DropdownMenuItem<String>(
                        value: null,
                        child: Text('No Plan Selected'),
                      ),
                      ...plans.map((plan) {
                        return DropdownMenuItem<String>(
                          value: plan.planId,
                          child: Text('${plan.planName} (${plan.planId})'),
                        );
                      }),
                    ],
                    onChanged: (value) {
                      setState(() {
                        _selectedPlanId = value;
                      });
                    },
                  );
                },
              ),
              const SizedBox(height: 16),
              
              // Time Duration Section
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.access_time,
                            color: widget.themeService.primaryColor,
                          ),
                          const SizedBox(width: 8),
                          const Text(
                            'Class Time Duration',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(
                            child: TextFormField(
                              controller: _startTimeController,
                              decoration: const InputDecoration(
                                labelText: 'Start Time',
                                hintText: '09:00',
                                border: OutlineInputBorder(),
                                prefixIcon: Icon(Icons.schedule),
                              ),
                              onTap: () async {
                                final TimeOfDay? picked = await showTimePicker(
                                  context: context,
                                  initialTime: TimeOfDay.now(),
                                );
                                if (picked != null && mounted) {
                                  _startTimeController.text =
                                      '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}';
                                }
                              },
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: TextFormField(
                              controller: _endTimeController,
                              decoration: const InputDecoration(
                                labelText: 'End Time',
                                hintText: '10:30',
                                border: OutlineInputBorder(),
                                prefixIcon: Icon(Icons.schedule),
                              ),
                              onTap: () async {
                                final TimeOfDay? picked = await showTimePicker(
                                  context: context,
                                  initialTime: TimeOfDay.now(),
                                );
                                if (picked != null && mounted) {
                                  _endTimeController.text =
                                      '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}';
                                }
                              },
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _durationController,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Duration (minutes)',
                          hintText: '90',
                          border: OutlineInputBorder(),
                          prefixIcon: Icon(Icons.timer),
                        ),
                        validator: (value) {
                          if (value != null && value.isNotEmpty) {
                            if (int.tryParse(value) == null) {
                              return 'Please enter a valid number';
                            }
                          }
                          return null;
                        },
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              SwitchListTile(
                title: const Text('Unlocked'),
                subtitle: const Text('Allow students to access this class'),
                value: _isUnlocked,
                onChanged: (value) {
                  setState(() {
                    _isUnlocked = value;
                  });
                },
              ),
              SwitchListTile(
                title: const Text('Active'),
                subtitle: const Text('Class is currently active'),
                value: _isActive,
                onChanged: (value) {
                  setState(() {
                    _isActive = value;
                  });
                },
              ),
              const SizedBox(height: 24),
              ElevatedButton(
                onPressed: _isLoading ? null : _saveClass,
                style: ElevatedButton.styleFrom(
                  backgroundColor: widget.themeService.primaryColor,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                ),
                child: _isLoading
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: LoadingWidget(
                          size: 20,
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : Text(
                        widget.classModel == null ? 'Add Class' : 'Update Class',
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

