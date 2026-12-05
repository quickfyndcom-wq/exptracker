/// Global application constants for FinTrack.
class AppConstants {
  AppConstants._();

  static const String appName = 'FinTrack';
  static const String appVersion = '1.0.0';
  static const String defaultPrimaryCurrency = 'AED';
  static const String defaultSecondaryCurrency = 'INR';
  static const String defaultTimezone = 'Asia/Dubai';
  static const String databaseName = 'fintrack.db';
  static const String secureStoragePrefix = 'fintrack_';

  /// Budget alert thresholds (percent of budget used).
  static const List<int> budgetAlertThresholds = [50, 75, 90, 100];

  /// Reminder offsets in days before due date.
  static const List<int> paymentReminderDays = [7, 3, 1, 0];

  static const int pinLength = 4;
  static const int autoLockMinutesDefault = 5;
  static const int maxAttachmentBytes = 5 * 1024 * 1024;
}

/// Supported ISO currency codes with minor-unit exponents.
class CurrencyCatalog {
  CurrencyCatalog._();

  static const Map<String, int> minorUnits = {
    'AED': 2,
    'INR': 2,
    'USD': 2,
    'EUR': 2,
    'GBP': 2,
    'SAR': 2,
    'QAR': 2,
    'KWD': 3,
    'BHD': 3,
    'OMR': 3,
    'JPY': 0,
  };

  static const List<String> popular = [
    'AED',
    'INR',
    'USD',
    'EUR',
    'GBP',
    'SAR',
    'QAR',
    'KWD',
    'BHD',
    'OMR',
  ];

  /// Friendly labels for UAE / India / others in loan & transfer pickers.
  static const Map<String, String> labels = {
    'AED': 'UAE · AED',
    'INR': 'India · INR',
    'USD': 'US · USD',
    'EUR': 'Euro · EUR',
    'GBP': 'UK · GBP',
    'SAR': 'Saudi · SAR',
    'QAR': 'Qatar · QAR',
    'KWD': 'Kuwait · KWD',
    'BHD': 'Bahrain · BHD',
    'OMR': 'Oman · OMR',
  };

  static int decimalsFor(String code) => minorUnits[code.toUpperCase()] ?? 2;

  static String labelFor(String code) =>
      labels[code.toUpperCase()] ?? code.toUpperCase();
}

/// Common country codes for multi-country bank accounts.
class CountryCatalog {
  CountryCatalog._();

  static const List<(String, String)> popular = [
    ('AE', 'United Arab Emirates'),
    ('IN', 'India'),
    ('US', 'United States'),
    ('GB', 'United Kingdom'),
    ('SA', 'Saudi Arabia'),
    ('QA', 'Qatar'),
    ('KW', 'Kuwait'),
    ('BH', 'Bahrain'),
    ('OM', 'Oman'),
    ('PK', 'Pakistan'),
    ('BD', 'Bangladesh'),
    ('PH', 'Philippines'),
    ('EG', 'Egypt'),
    ('CA', 'Canada'),
    ('AU', 'Australia'),
    ('DE', 'Germany'),
    ('FR', 'France'),
    ('SG', 'Singapore'),
    ('OTHER', 'Other'),
  ];

  static String labelFor(String code) {
    for (final (c, label) in popular) {
      if (c == code) return label;
    }
    return code;
  }
}

/// Route path constants.
class AppRoutes {
  AppRoutes._();

  static const String splash = '/';
  static const String onboarding = '/onboarding';
  static const String lock = '/lock';
  static const String home = '/home';
  static const String income = '/income';
  static const String transactions = '/transactions';
  static const String accounts = '/accounts';
  static const String expenses = '/expenses';
  static const String planner = '/planner';
  static const String more = '/more';
  static const String addTransaction = '/transactions/add';
  static const String transactionDetail = '/transactions/:id';
  static const String accountDetail = '/accounts/:id';
  static const String addAccount = '/accounts/add';
  static const String editAccount = '/accounts/:id/edit';
  static const String transfer = '/accounts/transfer';
  static const String cash = '/accounts/cash';
  static const String loans = '/loans';
  static const String loanDetail = '/loans/:id';
  static const String addLoan = '/loans/add';
  static const String personalDebts = '/debts';
  static const String debtHub = '/debt-hub';
  static const String debtPlanner = '/debt-hub/planner';
  static const String creditCards = '/credit-cards';
  static const String creditCardDetail = '/credit-cards/:id';
  static const String remittances = '/remittances';
  static const String bills = '/bills';
  static const String budgets = '/budgets';
  static const String savings = '/savings';
  static const String calendar = '/calendar';
  static const String reports = '/reports';
  static const String salary = '/salary';
  static const String settings = '/settings';
  static const String plans = '/settings/plans';
  static const String backup = '/backup';
  static const String cloud = '/cloud';
  static const String login = '/login';
  static const String inviteMember = '/invite';
  static const String notifications = '/notifications';
  static const String security = '/settings/security';
  static const String categories = '/settings/categories';
  static const String addIncomeSource = '/income/add';
}
