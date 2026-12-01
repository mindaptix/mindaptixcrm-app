class UserProfile {
  const UserProfile({
    required this.name,
    required this.email,
    required this.role,
    this.phone = '+91 98765 43210',
    this.department = 'Management & Engineering',
    this.avatar = 'KS',
  });

  final String name;
  final String email;
  final String role;
  final String phone;
  final String department;
  final String avatar;
}

class EmployeeItem {
  const EmployeeItem({
    required this.id,
    required this.name,
    required this.email,
    required this.role,
    required this.department,
    required this.designation,
    required this.phone,
    required this.status,
    this.avatar = '',
  });

  final String id;
  final String name;
  final String email;
  final String role;
  final String department;
  final String designation;
  final String phone;
  final String status;
  final String avatar;
}

class AttendanceRecord {
  const AttendanceRecord({
    required this.date,
    required this.checkIn,
    required this.checkOut,
    required this.status,
    required this.hours,
    this.isLocationVerified = true,
  });

  final String date;
  final String checkIn;
  final String checkOut;
  final String status;
  final String hours;
  final bool isLocationVerified;
}

class LeaveItem {
  const LeaveItem({
    required this.id,
    required this.type,
    required this.dates,
    required this.days,
    required this.reason,
    required this.status,
    this.appliedOn = '',
  });

  final String id;
  final String type;
  final String dates;
  final int days;
  final String reason;
  final String status;
  final String appliedOn;
}

class RegularizationItem {
  const RegularizationItem({
    required this.id,
    required this.date,
    required this.originalTime,
    required this.requestedTime,
    required this.reason,
    required this.status,
  });

  final String id;
  final String date;
  final String originalTime;
  final String requestedTime;
  final String reason;
  final String status;
}

class ClientPitchItem {
  const ClientPitchItem({
    required this.id,
    required this.leadName,
    required this.company,
    required this.dealValue,
    required this.stage,
    required this.owner,
    required this.lastUpdated,
  });

  final String id;
  final String leadName;
  final String company;
  final String dealValue;
  final String stage;
  final String owner;
  final String lastUpdated;
}

class ClientItem {
  const ClientItem({
    required this.id,
    required this.name,
    required this.company,
    required this.email,
    required this.phone,
    required this.activeProjects,
    required this.lifetimeValue,
    required this.status,
  });

  final String id;
  final String name;
  final String company;
  final String email;
  final String phone;
  final int activeProjects;
  final String lifetimeValue;
  final String status;
}

class MeetingItem {
  const MeetingItem({
    required this.id,
    required this.title,
    required this.time,
    required this.date,
    required this.platform,
    required this.attendees,
    this.isUrgent = false,
  });

  final String id;
  final String title;
  final String time;
  final String date;
  final String platform;
  final String attendees;
  final bool isUrgent;
}

class ProjectItem {
  const ProjectItem({
    required this.id,
    required this.title,
    required this.client,
    required this.progress,
    required this.deadline,
    required this.budget,
    required this.status,
    required this.teamCount,
  });

  final String id;
  final String title;
  final String client;
  final double progress;
  final String deadline;
  final String budget;
  final String status;
  final int teamCount;
}

class TaskItem {
  const TaskItem({
    required this.id,
    required this.title,
    required this.project,
    required this.assignee,
    required this.priority,
    required this.dueDate,
    required this.status,
  });

  final String id;
  final String title;
  final String project;
  final String assignee;
  final String priority;
  final String dueDate;
  final String status;
}

class DsrItem {
  const DsrItem({
    required this.id,
    required this.employeeName,
    required this.date,
    required this.tasksCompleted,
    required this.blockers,
    required this.planTomorrow,
    required this.status,
    this.hoursWorked = '8.5 hrs',
  });

  final String id;
  final String employeeName;
  final String date;
  final String tasksCompleted;
  final String blockers;
  final String planTomorrow;
  final String status;
  final String hoursWorked;
}

class SalaryItem {
  const SalaryItem({
    required this.month,
    required this.baseSalary,
    required this.hra,
    required this.allowances,
    required this.deductions,
    required this.netPay,
    required this.status,
  });

  final String month;
  final String baseSalary;
  final String hra;
  final String allowances;
  final String deductions;
  final String netPay;
  final String status;
}

class RewardItem {
  const RewardItem({
    required this.id,
    required this.title,
    required this.points,
    required this.category,
    required this.description,
    this.isClaimed = false,
  });

  final String id;
  final String title;
  final int points;
  final String category;
  final String description;
  final bool isClaimed;
}

class ExpenseItem {
  const ExpenseItem({
    required this.id,
    required this.title,
    required this.category,
    required this.amount,
    required this.date,
    required this.status,
    this.receipt = 'receipt_invoice.pdf',
  });

  final String id;
  final String title;
  final String category;
  final String amount;
  final String date;
  final String status;
  final String receipt;
}

class PaymentItem {
  const PaymentItem({
    required this.id,
    required this.invoiceNo,
    required this.client,
    required this.amount,
    required this.dueDate,
    required this.status,
  });

  final String id;
  final String invoiceNo;
  final String client;
  final String amount;
  final String dueDate;
  final String status;
}

class AssetItem {
  const AssetItem({
    required this.id,
    required this.name,
    required this.tag,
    required this.category,
    required this.assignedTo,
    required this.status,
  });

  final String id;
  final String name;
  final String tag;
  final String category;
  final String assignedTo;
  final String status;
}

class DocumentItem {
  const DocumentItem({
    required this.id,
    required this.title,
    required this.category,
    required this.size,
    required this.uploadDate,
    this.isCompany = false,
  });

  final String id;
  final String title;
  final String category;
  final String size;
  final String uploadDate;
  final bool isCompany;
}

class AnnouncementItem {
  const AnnouncementItem({
    required this.id,
    required this.title,
    required this.body,
    required this.date,
    required this.author,
    this.isUrgent = false,
  });

  final String id;
  final String title;
  final String body;
  final String date;
  final String author;
  final bool isUrgent;
}

class HolidayItem {
  const HolidayItem({
    required this.id,
    required this.name,
    required this.date,
    required this.day,
    this.isOptional = false,
  });

  final String id;
  final String name;
  final String date;
  final String day;
  final bool isOptional;
}
