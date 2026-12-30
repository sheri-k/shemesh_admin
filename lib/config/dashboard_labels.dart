import 'package:shemesh_admin/config/stat_consts.dart';

class DashboardLabels {
  static const String totalUsers = "סה'כ משתמשים רשומים";
  static const String quizzesToday = 'שאלונים שהוגשו היום';
  //static const String quizzesThisMonth = 'שאלונים שהוגשו בחודש האחרון';
  static const String quizzesThisMonth = 'שאלונים שהוגשו ב-30 הימים האחרונים';
  static const String activeUsers =
      'משתמשים רשומים פעילים (${StatConsts.daysForActiveUsers}  ימים אחרונים)';
  static const String newUsers =
      'משתמשים חדשים (${StatConsts.daysForNewUsers} ימים אחרונים)';
  static const String totalGuestQuizzes = 'סך השאלונים שהוגשו על ידי אורחים';
  static const String totalGuestLogins = 'סך כניסות כאורח';
  static const String guestQuizzesThisMonth =
      'שאלונים שהוגשו על ידי אורחים החודש';
  static const String quizzesThisCalendarMonth = 'שאלונים שהוגשו החודש';
  //static const String guestQuizzesToday = 'שאלונים שהוגשו על ידי אורחים היום';
  static const String guestQuizzesToday = 'שאלונים שהוגשו היום';
  static const String registeredUsersSection = 'משתמשים רשומים';
  static const String guestsSection = 'אורחים';
  static const String registeredUsersTooltip = 'משתמשים';
  static const String productionDatabase = 'אמיתי';
  static const String defaultDatabase = 'פיילוט';
  static const String groupsSection = 'קבוצות לימוד';
  static const String totalGroups = "סה'כ קבוצות";
  static const String newGroups =
      'קבוצות שנוצרו בשבוע האחרון (${StatConsts.daysForNewGroups} ימים)';
  static const String groupName = 'שם הקבוצה';
  static const String groupMembers = 'חברים (כולל מנהל)';
  static const String groupSharedToday = 'תוצאות ששותפו היום';
  static const String groupSharedTotal = 'תוצאות ששותפו מאז הקמת הקבוצה';
  static const String usersSinceDate = 'משתמשים שנרשמו מהתאריך שנבחר';
  static const String activeUsersSinceDate =
      'משתמשים רשומים פעילים מהתאריך שנבחר';
  static const String quizzesSinceDate = 'שאלונים שהוגשו מהתאריך שנבחר';
  static const String guestLoginsSinceDate = 'כניסות כאורח מהתאריך שנבחר';
  static const String groupsSinceDate = 'קבוצות קיימות שנוצרו מהתאריך שנבחר';
  static const String noGroups = 'אין קבוצות';
  static const String countFrom = 'ספירת נתונים מ:';
  static const String allData = 'הכל';
  static const String today = 'היום';
  static const String pickDate = 'בחר תאריך';
  static const String noDataFromDate = 'אין נתונים מהתאריך שנבחר';
}
