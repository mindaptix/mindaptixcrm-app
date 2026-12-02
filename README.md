# Mindaptix CRM Mobile (100% Native Flutter App)

A fully native Flutter application for Mindaptix CRM built with Material 3, modular architecture, and stateless widgets matching the production website layout.

## Project Structure

```text
lib/
├── main.dart                          # Application entry point
└── src/
    ├── app.dart                       # Root MaterialApp and authentication state coordinator
    ├── theme/
    │   ├── app_colors.dart            # Brand color tokens (Navy #07162D, Blue #2563EB, Violet #7C3AED, etc.)
    │   └── app_theme.dart             # Material 3 typography, inputs, cards, and button styles
    ├── models/
    │   └── crm_models.dart            # Clean typed data models (Employee, Task, Attendance, Project, etc.)
    ├── services/
    │   └── crm_api_service.dart       # Abstract CrmApiService interface + MockCrmApiService
    ├── widgets/
    │   ├── common/
    │   │   └── crm_widgets.dart       # Reusable StatelessWidgets (BrandLogo, StatusBadge, MetricCard, PageHeader, etc.)
    │   └── navigation/
    │       └── app_drawer.dart        # Grouped navigation drawer with 24 CRM modules + profile
    └── features/
        ├── auth/
        │   └── login_screen.dart      # Website-matching login card, form validation, and demo preview
        ├── dashboard/
        │   └── dashboard_screen.dart  # Executive snapshot banner, 4 KPI cards, deadlines, and schedule
        ├── people/
        │   └── people_screens.dart    # Employees, Attendance (GPS verified), Leaves, Regularization
        ├── sales/
        │   └── sales_screens.dart     # Client Pitch Tracker, Client Directory, Meetings
        ├── work/
        │   └── work_screens.dart      # Project Portfolio, Projects, Tasks, DSR (Daily Status Reports)
        ├── finance/
        │   └── finance_screens.dart   # Reports, Payroll, My Salary, Earn More, Expenses, Payments
        ├── resources/
        │   └── resources_screens.dart # Assets, Documents, Announcements, Holidays, Settings
        └── workspace/
            └── workspace_shell.dart   # Main workspace coordinator connecting drawer & bottom bar
```

## How to Plug in Your API Later

When you are ready to connect your live backend API:
1. Implement the `CrmApiService` interface in `lib/src/services/crm_api_service.dart`:
   ```dart
   class RealCrmApiService implements CrmApiService {
     // Your HTTP API calls here
   }
   ```
2. Pass it to `MindaptixCrmApp(apiService: RealCrmApiService())` in `lib/main.dart`.
3. That's it! Every screen automatically renders live data with zero changes to any UI widget.

## Running the App

```bash
flutter run
```
# mindaptix-crm-app
# mindaptixcrm-app
