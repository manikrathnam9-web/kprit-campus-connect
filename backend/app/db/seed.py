from datetime import datetime, timedelta, timezone

from sqlalchemy.orm import Session

from app.core.config import get_settings
from app.core.security import hash_password
from app.models.announcement import Announcement, SavedAnnouncement
from app.models.audit import SystemSetting
from app.models.calendar import CalendarEntry
from app.models.club import Category, Club, ClubMembership
from app.models.event import Event, EventRegistration, SavedEvent
from app.models.notification import Notification, NotificationPreference
from app.models.roster import InstitutionalRosterEntry
from app.models.submission import StudentSubmission
from app.models.user import User, UserRole


def ensure_default_metadata(db: Session) -> None:
    """Ensure baseline categories and system settings exist regardless of demo mode."""
    default_categories = [
        ("Technical", "technical", "event", "#1D4ED8", "memory"),
        ("Hackathons", "hackathons", "event", "#B84D00", "code"),
        ("Workshops", "workshops", "event", "#0F2647", "build"),
        ("Cultural", "cultural", "event", "#F97316", "theater_comedy"),
        ("Sports", "sports", "event", "#15803D", "sports_cricket"),
        ("Exams", "exams", "announcement", "#BA1A1A", "assignment"),
        ("Placement", "placement", "announcement", "#1D4ED8", "work"),
        ("Academic", "academic", "announcement", "#0F2647", "school"),
        ("Holidays", "holidays", "announcement", "#15803D", "beach_access"),
    ]
    for name, slug, scope, color_hex, icon_name in default_categories:
        if not db.query(Category).filter(Category.slug == slug).first():
            db.add(
                Category(
                    name=name,
                    slug=slug,
                    scope=scope,
                    color_hex=color_hex,
                    icon_name=icon_name,
                )
            )

    default_settings = [
        ("institution_name", "KPRIT (Kommuri Pratap Reddy Institute of Technology)", "Official campus name"),
        ("require_email_verification", "true", "Require OTP/link verification before full portal access"),
        ("require_student_id_roster", "true", "Validate Student IDs against institutional roster"),
        ("allow_personal_emails", "true", "Allow personal email addresses alongside @kprit.ac.in"),
        ("announcement_auto_approve_faculty", "true", "Auto-approve announcements published by verified faculty"),
    ]
    for key, value, desc in default_settings:
        if not db.query(SystemSetting).filter(SystemSetting.key == key).first():
            db.add(SystemSetting(key=key, value=value, description=desc))

    db.commit()


def seed_demo_data(db: Session) -> None:
    """Seed clearly marked DEMO records ONLY in development/demo environments."""
    settings = get_settings()
    ensure_default_metadata(db)

    if settings.is_production or not settings.DEMO_SEED_ENABLED:
        return

    # Skip if already seeded
    if db.query(User).filter(User.email == "aarav.sharma@kprit.ac.in").first():
        return

    now = datetime.now(timezone.utc)

    # 1. Demo Authorized Roster Entries (clearly marked is_demo=True)
    demo_roster = [
        ("22K91A0542", "Aarav Sharma", "CSE", 2022, "aarav.sharma@kprit.ac.in"),
        ("22K91A0543", "Diya Reddy", "CSE", 2022, "diya.reddy@kprit.ac.in"),
        ("23K91A0601", "Rohan Verma", "AIML", 2023, "rohan.verma@kprit.ac.in"),
        ("24K91A0412", "Ananya Rao", "ECE", 2024, "ananya.rao@kprit.ac.in"),
        ("24K91A1205", "Karthik Nair", "IT", 2024, "karthik.nair@kprit.ac.in"),
    ]
    for sid, name, dept, year, mail in demo_roster:
        if not db.query(InstitutionalRosterEntry).filter(InstitutionalRosterEntry.student_id == sid).first():
            db.add(
                InstitutionalRosterEntry(
                    student_id=sid,
                    full_name=name,
                    department=dept,
                    admission_year=year,
                    official_email=mail,
                    is_active=True,
                    is_demo=True,
                )
            )

    # 2. Demo Accounts (Student, Faculty, Admin)
    student = User(
        email="aarav.sharma@kprit.ac.in",
        full_name="Aarav Sharma",
        student_id="22K91A0542",
        department="CSE",
        year_semester="3rd Year, Sem VI",
        phone="+91 98765 43210",
        bio="B.Tech CSE undergraduate passionate about AI, Cloud Native systems, and campus hackathons.",
        role=UserRole.STUDENT.value,
        password_hash=hash_password("Student@123"),
        is_active=True,
        is_email_verified=True,
        is_student_id_verified=True,
    )
    faculty = User(
        email="faculty@kprit.ac.in",
        full_name="Dr. Priya Deshmukh",
        employee_id="KPRIT-FAC-104",
        department="CSE",
        year_semester="Associate Professor",
        bio="Faculty Coordinator for IEEE KPRIT Student Branch and AI Research Group.",
        role=UserRole.FACULTY.value,
        password_hash=hash_password("Faculty@123"),
        is_active=True,
        is_email_verified=True,
        is_student_id_verified=True,
    )
    admin = User(
        email="admin@kprit.ac.in",
        full_name="Prof. Vikram Kulkarni",
        employee_id="KPRIT-ADM-001",
        department="Administration",
        year_semester="Dean of Student Affairs",
        bio="Campus Connect Portal Administrator.",
        role=UserRole.ADMIN.value,
        password_hash=hash_password("Admin@123"),
        is_active=True,
        is_email_verified=True,
        is_student_id_verified=True,
    )
    db.add_all([student, faculty, admin])
    db.flush()

    for usr in [student, faculty, admin]:
        db.add(NotificationPreference(user_id=usr.id))

    # 3. Demo Clubs
    clubs = [
        Club(
            name="IEEE KPRIT Student Branch",
            short_code="IEEE",
            description="Official IEEE student chapter hosting national hackathons, paper contests, and technical colloquia.",
            category="Technical",
            department="CSE",
            coordinator_name="Riya Verma",
            faculty_advisor_id=faculty.id,
            meeting_schedule="Wednesdays • 04:00 PM • Seminar Hall A",
            is_verified=True,
        ),
        Club(
            name="CSE Coding Club",
            short_code="CODE",
            description="Peer-led competitive programming, Generative AI bootcamps, and open-source sprints.",
            category="Workshops",
            department="CSE",
            coordinator_name="Aarav Sharma",
            faculty_advisor_id=faculty.id,
            meeting_schedule="Fridays • 03:30 PM • Innovation Lab 2",
            is_verified=True,
        ),
        Club(
            name="ECE Robotics Society",
            short_code="ROBO",
            description="Embedded systems, autonomous drones, and IoT hardware prototyping society.",
            category="Technical",
            department="ECE",
            coordinator_name="Suhas Reddy",
            faculty_advisor_id=faculty.id,
            meeting_schedule="Saturdays • 10:30 AM • ECE Lab",
            is_verified=True,
        ),
        Club(
            name="Student Cultural Council",
            short_code="CULT",
            description="Music, dance, theatre, and annual KPRIT Rhythm cultural showcase.",
            category="Cultural",
            department="Campus-Wide",
            coordinator_name="Meera Krishnan",
            faculty_advisor_id=admin.id,
            meeting_schedule="Thursdays • 04:30 PM • Amphitheatre",
            is_verified=True,
        ),
    ]
    db.add_all(clubs)
    db.flush()

    db.add(ClubMembership(club_id=clubs[0].id, user_id=student.id, role_in_club="member"))
    db.add(ClubMembership(club_id=clubs[1].id, user_id=student.id, role_in_club="coordinator"))

    # 4. Demo Events
    events = [
        Event(
            title="KPRIT TechFest & 24-Hr Hackathon 2026",
            description=(
                "Build real-world solutions in teams of 2 to 4 across tracks in AI/ML, FinTech, "
                "Smart Campus IoT, and Sustainable Tech. Mentors from industry partners will guide teams "
                "overnight, with Rs. 50,000 in total prizes and internship fast-tracks."
            ),
            category="Hackathons",
            venue="Main Auditorium, Block A",
            organizer_name="IEEE KPRIT Student Branch",
            coordinator_info="Coord: Riya Verma • Dept. of CSE",
            club_id=clubs[0].id,
            start_at=now + timedelta(days=11, hours=9),
            end_at=now + timedelta(days=12, hours=9),
            registration_deadline=now + timedelta(days=10),
            max_seats=200,
            status="open",
            is_featured=True,
            is_approved=True,
            created_by_id=faculty.id,
        ),
        Event(
            title="Generative AI & Cloud Bootcamp",
            description=(
                "Hands-on full-day workshop covering LLM orchestration, vector databases, "
                "and containerized cloud deployment with live lab credits for participants."
            ),
            category="Workshops",
            venue="Seminar Hall B, CSE Block",
            organizer_name="CSE Coding Club",
            coordinator_info="Coord: Dr. Priya Deshmukh • CSE",
            club_id=clubs[1].id,
            start_at=now + timedelta(days=8, hours=10),
            end_at=now + timedelta(days=8, hours=16),
            registration_deadline=now + timedelta(days=7),
            max_seats=120,
            status="open",
            is_featured=False,
            is_approved=True,
            created_by_id=faculty.id,
        ),
        Event(
            title="KPRIT Rhythm & Cultural Night",
            description=(
                "Annual evening celebration featuring student bands, classical & contemporary dance ensembles, "
                "stand-up showcase, and food stalls at the Open Air Amphitheatre."
            ),
            category="Cultural",
            venue="Open Air Amphitheatre",
            organizer_name="Student Cultural Council",
            coordinator_info="Coord: Meera Krishnan • Cultural Council",
            club_id=clubs[3].id,
            start_at=now + timedelta(days=17, hours=17, minutes=30),
            end_at=now + timedelta(days=17, hours=21, minutes=30),
            registration_deadline=now + timedelta(days=16),
            max_seats=500,
            status="open",
            is_featured=False,
            is_approved=True,
            created_by_id=admin.id,
        ),
        Event(
            title="Embedded Systems & IoT Expo",
            description=(
                "Live hardware exhibition by 3rd and 4th-year ECE and EEE teams showcasing smart agriculture, "
                "edge vision, and campus energy telemetry prototypes."
            ),
            category="Technical",
            venue="ECE Innovation Lab",
            organizer_name="ECE Robotics Society",
            coordinator_info="Coord: Suhas Reddy • ECE",
            club_id=clubs[2].id,
            start_at=now + timedelta(days=19, hours=11),
            end_at=now + timedelta(days=19, hours=16),
            registration_deadline=now + timedelta(days=18),
            max_seats=150,
            status="open",
            is_featured=False,
            is_approved=True,
            created_by_id=faculty.id,
        ),
        Event(
            title="Inter-Department Cricket Cup",
            description=(
                "Knockout T20 inter-departmental tournament across CSE, AIML, ECE, EEE, MECH, and CIVIL."
            ),
            category="Sports",
            venue="KPRIT Cricket Ground",
            organizer_name="Physical Education Dept.",
            coordinator_info="Coord: Coach Ramesh Goud",
            start_at=now + timedelta(days=24, hours=7, minutes=30),
            end_at=now + timedelta(days=25, hours=17),
            registration_deadline=now + timedelta(days=20),
            max_seats=180,
            status="closing_soon",
            is_featured=False,
            is_approved=True,
            created_by_id=admin.id,
        ),
    ]
    db.add_all(events)
    db.flush()

    # Demo registration & saved events for student
    db.add(
        EventRegistration(
            event_id=events[1].id,
            user_id=student.id,
            pass_code="KPR-8492",
            status="confirmed",
        )
    )
    db.add(SavedEvent(event_id=events[0].id, user_id=student.id))
    db.add(SavedEvent(event_id=events[1].id, user_id=student.id))

    # 5. Demo Announcements
    announcements = [
        Announcement(
            title="B.Tech Sem VI Mid-Term Exam Timetable Released",
            content=(
                "Mid-term examinations for CSE, AIML, and ECE commence on 05 Jan 2027. "
                "Students must carry their KPRIT ID card to the exam hall and download room allotments from the Exam Cell portal."
            ),
            topic="Exams",
            priority="urgent",
            issuer_name="Examination Cell",
            moderation_status="approved",
            is_pinned=True,
            author_id=admin.id,
            published_at=now - timedelta(hours=2),
        ),
        Announcement(
            title="TCS Ninja & Infosys Campus Recruitment",
            content=(
                "Eligible 2027 graduating batch students with 65%+ aggregate can submit their resumes "
                "at the T&P portal before 16 Dec, 5:00 PM."
            ),
            topic="Placement",
            priority="important",
            issuer_name="T&P Cell",
            moderation_status="approved",
            is_pinned=True,
            author_id=faculty.id,
            published_at=now - timedelta(days=1),
        ),
        Announcement(
            title="Mini-Project Abstract Submission Deadline",
            content=(
                "3rd-year teams must submit signed project abstracts to their department coordinators "
                "by Friday, 18 Dec 2026."
            ),
            topic="Academic",
            priority="important",
            issuer_name="Academic Dean",
            moderation_status="approved",
            is_pinned=False,
            author_id=faculty.id,
            published_at=now - timedelta(days=2),
        ),
        Announcement(
            title="Winter & Christmas Holiday Circular",
            content=(
                "KPRIT campus will remain closed on 25 Dec 2026 on account of Christmas. "
                "Regular classes and lab sessions resume on 26 Dec."
            ),
            topic="Holidays",
            priority="general",
            issuer_name="Principal Office",
            moderation_status="approved",
            is_pinned=False,
            author_id=admin.id,
            published_at=now - timedelta(days=4),
        ),
        Announcement(
            title="Extended Library Hours During Pre-Exams",
            content="The Central Digital Library stays open until 8:30 PM on weekdays from 15 Dec to 15 Jan.",
            topic="Academic",
            priority="general",
            issuer_name="Central Library",
            moderation_status="approved",
            is_pinned=False,
            author_id=faculty.id,
            published_at=now - timedelta(days=6),
        ),
    ]
    db.add_all(announcements)
    db.flush()

    db.add(SavedAnnouncement(announcement_id=announcements[0].id, user_id=student.id))

    # 6. Demo Calendar Entries
    calendar_entries = [
        CalendarEntry(
            title="TCS & Infosys Drive Deadline",
            description="Final resume submission cutoff on T&P Portal.",
            entry_type="placement",
            start_at=now + timedelta(days=5, hours=17),
            location="T&P Portal",
            created_by_id=faculty.id,
        ),
        CalendarEntry(
            title="Generative AI & Cloud Bootcamp",
            description="CSE Coding Club hands-on technical workshop.",
            entry_type="event",
            start_at=events[1].start_at,
            end_at=events[1].end_at,
            location="Seminar Hall B",
            linked_event_id=events[1].id,
            created_by_id=faculty.id,
        ),
        CalendarEntry(
            title="KPRIT TechFest 24-Hr Hackathon",
            description="Inter-college flagship hackathon.",
            entry_type="event",
            start_at=events[0].start_at,
            end_at=events[0].end_at,
            location="Main Auditorium",
            linked_event_id=events[0].id,
            created_by_id=faculty.id,
        ),
        CalendarEntry(
            title="Christmas Campus Holiday",
            description="College closed on account of Christmas.",
            entry_type="holiday",
            start_at=now + timedelta(days=14),
            is_all_day=True,
            location="College Closed",
            created_by_id=admin.id,
        ),
        CalendarEntry(
            title="B.Tech Sem VI Mid-Term Exams Begin",
            description="Morning & Afternoon sessions per Exam Cell timetable.",
            entry_type="exam",
            start_at=now + timedelta(days=25, hours=9, minutes=30),
            location="Academic Blocks A & B",
            created_by_id=admin.id,
        ),
    ]
    db.add_all(calendar_entries)

    # 7. Demo Student Submission
    db.add(
        StudentSubmission(
            student_id=student.id,
            title="Open Source Linux & Git InstallFest",
            submission_type="event_proposal",
            category="Workshops",
            description="Peer workshop helping 1st-year CSE/AIML students set up Git, Linux dual-boot, and Python environments.",
            proposed_date=now + timedelta(days=21, hours=14),
            proposed_venue="Seminar Hall C",
            status="pending",
        )
    )

    # 8. Demo Notifications
    notifs = [
        Notification(
            user_id=student.id,
            title="New Exam Circular",
            body="B.Tech Sem VI Mid-Term timetable has been published by the Exam Cell.",
            category="announcement",
            priority="urgent",
            reference_type="announcement",
            reference_id=announcements[0].id,
            is_read=False,
            created_at=now - timedelta(hours=2),
        ),
        Notification(
            user_id=student.id,
            title="Upcoming Event Reminder",
            body="Generative AI & Cloud Bootcamp starts soon in Seminar Hall B.",
            category="event_reminder",
            priority="important",
            reference_type="event",
            reference_id=events[1].id,
            is_read=False,
            created_at=now - timedelta(hours=5),
        ),
        Notification(
            user_id=student.id,
            title="Registration Confirmed",
            body="Your seat for Generative AI & Cloud Bootcamp (ID #KPR-8492) is confirmed.",
            category="registration",
            priority="normal",
            reference_type="event",
            reference_id=events[1].id,
            is_read=True,
            created_at=now - timedelta(days=1),
        ),
        Notification(
            user_id=student.id,
            title="Academic Notification",
            body="Mini-Project abstract submission window closes on 18 Dec 2026.",
            category="academic",
            priority="normal",
            reference_type="announcement",
            reference_id=announcements[2].id,
            is_read=True,
            created_at=now - timedelta(days=2),
        ),
    ]
    db.add_all(notifs)
    db.commit()
