# DevDock --- Product Requirements Document (PRD)

  Document Information   Details
  ---------------------- ----------------------------------------------
  Product                DevDock
  Document type          Product Requirements Document
  Version                2.0
  Status                 Proposed MVP
  Platform               macOS desktop
  Product category       Developer Workspace & Project Command Center
  Architecture           Local-first desktop application
  Frontend               React + TypeScript
  Desktop framework      Tauri 2
  Backend                Rust
  Database               SQLite

------------------------------------------------------------------------

## 1. Product Overview

DevDock is a macOS desktop application for organizing workspaces and
projects, launching projects in the appropriate IDE, and bringing GitHub
activity, deployment environments, and project resources into one place.

A user can create separate workspaces such as Personal, Office,
Freelance, and Learning. Each workspace contains projects. A project can
have one or more local directories, IDE preferences, GitHub
repositories, deployment environments, and external resource links.

DevDock should be local-first: core project-management and launch
features must work offline, without requiring an account or a hosted
backend. GitHub and deployment integrations are optional connected
services.

### Product objective

Give developers one place to organize their development work and quickly
access the tools, repositories, activity, and environments associated
with each project.

### Core value proposition

**Organize workspaces. Manage projects. Understand repository activity.
Open anything quickly.**

## 2. Problem Statement

Developers often manage projects across different folders, IDEs, GitHub
repositories, deployment providers, and external tools. This creates
several sources of friction:

1.  Project directories are scattered across the file system.
2.  Different projects may need different IDEs.
3.  Project ideas and active work are not organized in one place.
4.  GitHub pull requests, issues, commits, and repository details
    require navigating between repositories.
5.  Production, staging, preview, documentation, and design links are
    scattered.
6.  Personal, office, freelance, and learning work can become mixed
    together.
7.  A project overview rarely shows local development context and remote
    repository activity together.

DevDock addresses these problems with a workspace-based project hub.

## 3. Product Goals

  -----------------------------------------------------------------------
  ID                                  Goal
  ----------------------------------- -----------------------------------
  G1                                  Organize projects into multiple
                                      workspaces.

  G2                                  Launch a project in its configured
                                      IDE with one action.

  G3                                  Track project status and technical
                                      category.

  G4                                  Connect one or more GitHub
                                      repositories to a project.

  G5                                  View repository metadata, pull
                                      requests, issues, commits, and
                                      available statistics.

  G6                                  Store deployment environments and
                                      project resource links.

  G7                                  Provide project-level and
                                      workspace-level overviews.

  G8                                  Keep core functionality local-first
                                      and available offline.

  G9                                  Protect connected-service
                                      credentials and respect provider
                                      permissions.
  -----------------------------------------------------------------------

## 4. Non-Goals

The following are outside the initial MVP:

-   Team chat or real-time collaboration.
-   Replacing Jira, Linear, Trello, or GitHub Projects.
-   Full task, sprint, or project-management workflows.
-   Hosting Git repositories.
-   Replacing GitHub's code review interface.
-   Running CI/CD pipelines.
-   Automatically deploying applications.
-   Mandatory cloud synchronization.
-   A hosted web application.
-   AI code generation or autonomous coding agents.

These may be evaluated after the core product is stable.

## 5. Target Users and Use Cases

### Primary user

An individual developer who works across multiple projects and contexts,
including personal, professional, freelance, and learning projects.

### Main use cases

-   Switch between Personal and Office workspaces.
-   Save an idea before creating its directory or repository.
-   Open a local project in Cursor, VS Code, WebStorm, or another
    configured IDE.
-   Associate frontend and backend repositories with one project.
-   Review open pull requests and issues without first navigating to
    each repository.
-   Check recent commits and repository metadata.
-   Keep production, staging, and preview URLs accessible.
-   Find project documentation, Figma files, API tools, and project
    boards.
-   See a summary of activity across a workspace.

## 6. Core Domain Model

The application must keep these concepts separate:

### 6.1 Workspace

An organizational container, such as Personal, Office, Freelance, or
Learning. A workspace contains projects and has its own dashboard and
preferences.

A workspace is an organizational boundary, not a security boundary.

### 6.2 Project

A product, application, service, experiment, or learning effort. A
project belongs to one workspace and may exist before a local directory
or GitHub repository exists.

### 6.3 Repository

A Git repository connected to a project. A project can have multiple
repositories, such as frontend, backend, mobile, and infrastructure
repositories.

### 6.4 Environment / Deployment

A named environment associated with a project, such as Development,
Preview, Staging, or Production. An environment may have a URL and
optional provider integration.

### 6.5 Project Link

An external resource associated with a project, such as documentation,
Figma, Swagger, Postman, a database console, or a project board.

### 6.6 Connected Account

An authorized identity for an external provider, such as GitHub.
Credentials belong to the account connection and must not be stored in
plain text in the application database.

## 7. Workspace Management

### 7.1 Default workspace types

-   Personal
-   Office
-   Freelance
-   Learning
-   Custom

These are suggested defaults, not hard-coded limitations. Users can
create workspaces with custom names.

### 7.2 Workspace fields

  Field         Type        Required
  ------------- ----------- ----------
  ID            UUID        Yes
  Name          String      Yes
  Description   Text        No
  Icon          String      No
  Color         String      No
  Archived      Boolean     Yes
  Created at    Timestamp   Yes
  Updated at    Timestamp   Yes

### 7.3 Workspace capabilities

Users can:

-   Create, rename, edit, archive, and delete workspaces.
-   Set a workspace icon and color.
-   View a workspace-specific dashboard.
-   View projects belonging to that workspace.
-   Filter workspace activity by project and event type.
-   Configure workspace visibility on the global dashboard.
-   Switch workspaces from the main sidebar.

Switching workspaces should preserve useful navigation context where
practical.

### 7.4 Workspace deletion

Deleting a workspace must not delete local project directories, GitHub
repositories, deployments, or external resources. The application must
explain what application metadata will be removed and require
confirmation.

## 8. Project Management

### 8.1 Project fields

  Field              Type                        Required
  ------------------ --------------------------- ----------
  ID                 UUID                        Yes
  Workspace ID       Foreign key                 Yes
  Name               String                      Yes
  Description        Text                        No
  Icon               String or image reference   No
  Status             Enum                        Yes
  Category ID        Foreign key                 No
  Local directory    Path                        No
  Preferred IDE ID   Foreign key                 No
  Favorite           Boolean                     Yes
  Start date         Date                        No
  Notes              Text                        No
  Created at         Timestamp                   Yes
  Updated at         Timestamp                   Yes
  Last opened at     Timestamp                   No

### 8.2 Project status

  Status        Meaning
  ------------- ----------------------------------------------
  Idea          Concept saved for future work
  Planning      Requirements or architecture being defined
  In Progress   Actively under development
  On Hold       Temporarily paused
  Completed     Work considered finished
  Archived      Retained but hidden from normal active views

Status must be editable at any time. Status is a lifecycle value, not a
measure of GitHub activity or deployment health.

### 8.3 Project categories

Suggested default categories:

-   Web Development
-   Mobile Application
-   Backend / API
-   Full Stack
-   AI / Machine Learning
-   DSA / Learning
-   Automation
-   Other

Users can create, rename, and delete custom categories.

**Distinction:** Status describes the project's lifecycle. Category
describes its technical domain.

### 8.4 Project management requirements

Users must be able to:

-   Create, view, edit, and delete project records.
-   Add an idea without a directory, IDE, or repository.
-   Assign a workspace, status, category, icon, and tags.
-   Add notes and a description.
-   Mark projects as favorites.
-   Search and filter projects.
-   View recently opened projects.
-   Archive and restore projects.

Deleting a project record must never delete local files or remote
repositories.

## 9. Local Directory and IDE Management

### 9.1 Directory management

Users can select a project directory through the native macOS folder
picker.

Requirements:

-   Select and change an existing directory.
-   Display the selected path.
-   Open the directory in Finder.
-   Validate whether the directory exists.
-   Show a clear warning when a configured directory is missing.
-   Support paths containing spaces and special characters.
-   Do not move, modify, or delete project files as part of ordinary
    project management.

Directory and IDE fields are optional, particularly for projects in the
Idea or Planning stages.

### 9.2 IDE support

Initial IDE targets:

-   Visual Studio Code
-   Cursor
-   WebStorm
-   IntelliJ IDEA
-   Android Studio
-   Xcode
-   Zed
-   Custom application

Requirements:

-   Configure a preferred IDE per project.
-   Detect installed applications where possible.
-   Allow custom application or executable paths.
-   Validate the selected IDE before launch.
-   Explain when an IDE or its command-line launcher is unavailable.
-   Allow the user to change the IDE without changing the project
    directory.

### 9.3 One-click project launch

The primary action on a configured project is **Open Project**.

Expected flow:

1.  Validate the project directory.
2.  Resolve the configured IDE.
3.  Launch the IDE and pass the directory as an argument.
4.  Report launch failures clearly.
5.  Update the project's last-opened timestamp after a successful
    launch.

Example CLI invocations:

``` bash
code "/Users/username/Projects/my-project"
cursor "/Users/username/Projects/my-project"
webstorm "/Users/username/Projects/my-project"
```

Implementation must use safe native process execution with argument
arrays. Do not interpolate user-controlled paths into shell command
strings.

Acceptance criteria:

-   The configured IDE opens the correct directory.
-   Paths with spaces and special characters work.
-   A missing directory produces an actionable error.
-   An unavailable IDE produces an actionable error.
-   The launch action does not require manual Finder navigation.

## 10. GitHub Integration

GitHub integration is a major product capability but is optional. Users
must be able to use DevDock's local project features without connecting
GitHub.

### 10.1 Account connection

Use an appropriate GitHub authorization flow. Support connecting and
disconnecting accounts, handling revoked or expired authorization, and
requesting only necessary permissions.

The application must not embed a GitHub client secret in the frontend or
desktop binary.

### 10.2 Repository association

Users can:

-   Browse repositories available to their authorized account.
-   Search for a repository.
-   Connect one or more repositories to a project.
-   Mark one repository as the project's primary repository.
-   Disconnect a repository without deleting it from GitHub.
-   Open a repository in the browser.
-   Copy its URL.

A project may have multiple repositories. Each repository has
independent metadata and activity.

### 10.3 Repository overview

Where authorized and available, display:

-   Repository name and description.
-   Owner and repository URL.
-   Public or private visibility.
-   Default branch.
-   Primary language.
-   Stars and forks.
-   Open issue count.
-   Open pull request count.
-   Latest commit.
-   Last updated date.
-   Available contributor and language information.

### 10.4 Pull requests

Display:

-   Open, closed, and merged pull requests.
-   PR title and number.
-   Author.
-   Source and target branches.
-   Review or merge status where available.
-   Created and updated dates.
-   Link to open the PR on GitHub.

MVP scope: read-only PR listing and navigation to GitHub. Creating,
reviewing, approving, and merging PRs are future capabilities.

### 10.5 Issues

Display:

-   Open and closed issues.
-   Issue title and number.
-   Labels.
-   Assignees.
-   Milestones where available.
-   Created and updated dates.
-   Link to open the issue on GitHub.

MVP scope: read-only issue listing and navigation to GitHub. Creating
and editing issues are future capabilities.

### 10.6 Commits and repository activity

Where API access allows, display:

-   Recent commits.
-   Commit message.
-   Author.
-   Commit date.
-   Branch information where available.
-   Link to the commit on GitHub.

### 10.7 Repository statistics

Potential statistics include:

-   Stars.
-   Forks.
-   Open issues.
-   Open pull requests.
-   Commit activity.
-   Contributors.
-   Language breakdown.

Only display metrics that can be retrieved reliably. Distinguish
repository metadata from time-windowed activity metrics.

### 10.8 Data freshness and API limits

Every synchronized GitHub section must show its last successful
synchronization time.

Requirements:

-   Provide manual refresh.
-   Support background refresh with reasonable intervals.
-   Handle API rate limits.
-   Handle network errors and authorization failures.
-   Preserve the last successfully retrieved data when a refresh fails.
-   Clearly label cached data and its age.
-   Never present fabricated or stale data as live data.

## 11. Local Git Integration

Local Git status and GitHub API information are separate capabilities.

When a project directory contains a Git repository, DevDock may display:

-   Current branch.
-   Modified file count.
-   Staged file count.
-   Untracked file count.
-   Ahead and behind counts when available.
-   Latest local commit.
-   Configured remote URLs.

MVP local Git scope should be read-only. Commit, push, pull, branch
deletion, and other mutating Git actions are future enhancements.

The application must handle directories that are not Git repositories
and repositories whose remotes cannot be reached.

## 12. Deployment and Environment Management

### 12.1 Environment types

Suggested defaults:

-   Development
-   Preview
-   Staging
-   Production
-   Custom

Users can create custom environment names.

### 12.2 Environment fields

  Field              Type          Required
  ------------------ ------------- ----------
  ID                 UUID          Yes
  Project ID         Foreign key   Yes
  Name               String        Yes
  Environment type   String        Yes
  Provider           String        No
  URL                URL           Yes
  Branch             String        No
  Status             Enum          No
  Last deployed at   Timestamp     No
  Notes              Text          No

### 12.3 Initial deployment providers

-   Vercel
-   Netlify
-   Render
-   Railway
-   Cloudflare Pages
-   Firebase Hosting
-   Custom URL

### 12.4 MVP deployment scope

Manual registration is required for MVP:

-   Add and edit environment URLs.
-   Select a provider or use a custom provider.
-   Add branch and notes.
-   Open the URL in the default browser.
-   Copy the URL.
-   Display the configured environment.

Automatic deployment history, build status, provider synchronization,
and deployment webhooks are future enhancements.

### 12.5 Deployment status semantics

A configured URL does not prove that a deployment is healthy.

Use distinct states:

-   **Configured:** A URL has been registered.
-   **Live:** A provider integration has confirmed a successful
    deployment or health check.
-   **Failed:** An integration has reported a deployment failure.
-   **Unknown:** Status has not been checked or cannot be determined.

Do not label a manually registered URL as Live without verification.

## 13. Project Links and Resources

Every project can contain unlimited external links.

Suggested link types:

  Type            Example
  --------------- -----------------------
  GitHub          Repository URL
  Live Website    Production URL
  Staging         Staging URL
  Documentation   Project documentation
  Figma           Design file
  API             Swagger or Postman
  Database        Database dashboard
  Project Board   Jira, Linear, Trello
  Other           Custom URL

Each link supports:

-   Title.
-   URL.
-   Type.
-   Description.
-   Icon.
-   Pinned or favorite state.
-   Open in browser action.
-   Copy URL action.

Links are user-managed and do not require provider integrations.

## 14. Project Command Center

Each project has a detail view combining local development information
and connected services.

### 14.1 Project overview

Display:

-   Project name, icon, description, workspace, category, and status.
-   Open Project action.
-   Open Folder action.
-   Open Repository action.
-   Repository summary and statistics.
-   Open PR and issue summaries.
-   Recent commits where available.
-   Deployment environments and URLs.
-   Pinned project resources.
-   Recent project activity.

### 14.2 Project navigation

Suggested tabs:

1.  Overview
2.  Repositories
3.  Pull Requests
4.  Issues
5.  Commits
6.  Deployments
7.  Links & Resources
8.  Settings

Tabs requiring unavailable integrations should explain how to connect
the relevant service rather than showing misleading empty data.

## 15. Workspace and Global Dashboards

### 15.1 Workspace dashboard

Each workspace dashboard can display:

-   Total projects.
-   Projects by status.
-   Active projects.
-   Completed projects.
-   Projects on hold.
-   Connected repositories.
-   Total open PRs across connected repositories.
-   Total open issues across connected repositories.
-   Recent commits.
-   Deployment overview.
-   Recent activity.

Aggregated GitHub counts must account for duplicate repository
associations so that the same repository is not counted twice within a
workspace.

### 15.2 Global dashboard

The global dashboard aggregates information across selected workspaces.

Users can:

-   Filter by workspace.
-   Hide workspaces from global summaries.
-   View recently opened projects.
-   View favorite projects.
-   Search across workspaces.
-   Review recent activity.

### 15.3 Activity feed

Potential events:

-   Pull request opened.
-   Pull request merged.
-   Issue created.
-   Issue closed.
-   Commit pushed.
-   Deployment completed, when provider integration is available.
-   Project status changed.
-   Project opened.

Activity should be filterable by workspace, project, and event type.
Each event should retain its source and timestamp.

## 16. User Interface Requirements

### 16.1 Main navigation

Suggested sidebar:

-   Global Dashboard
-   Workspace switcher
-   All Projects
-   Favorites
-   Recent
-   Activity
-   Categories
-   Connected Accounts
-   Settings

Within a workspace, provide:

-   Overview
-   Projects
-   Repositories
-   Activity
-   Workspace Settings

### 16.2 Project cards

Each project card should show:

-   Icon.
-   Name.
-   Short description.
-   Workspace or category context where relevant.
-   Project status.
-   Preferred IDE.
-   Repository indicator.
-   Favorite indicator.
-   Last-opened information.
-   Open Project action.
-   More actions menu.

### 16.3 Design principles

-   Native-feeling macOS experience.
-   Clean, minimal interface.
-   Dark and light themes.
-   Clear information hierarchy.
-   Consistent spacing and typography.
-   Lucide icons.
-   Accessible keyboard navigation.
-   Useful loading, empty, error, and disconnected states.
-   Avoid overwhelming project cards with every available statistic;
    reserve detail for the project overview.

## 17. Functional Requirements and Priorities

  Feature                                Priority   Target release
  -------------------------------------- ---------- ----------------
  Multiple workspaces                    P0         MVP
  Workspace switching                    P0         MVP
  Project CRUD                           P0         MVP
  Project categories and statuses        P0         MVP
  Directory selection and validation     P0         MVP
  IDE configuration and launch           P0         MVP
  GitHub account connection              P0         MVP
  Repository association                 P0         MVP
  Repository overview                    P0         MVP
  Read-only PR listing                   P0         MVP
  Read-only issue listing                P0         MVP
  Available repository statistics        P0         MVP
  Manual deployment URL management       P0         MVP
  Custom project links                   P0         MVP
  Search and filtering                   P0         MVP
  Local Git status                       P1         Phase 2
  Commit history                         P1         Phase 2
  Activity feed                          P1         Phase 2
  Favorites and recent projects          P1         Phase 2
  Workspace analytics                    P1         Phase 2
  Automatic deployment synchronization   P2         Phase 3
  GitHub webhooks                        P2         Phase 3
  Menu bar launcher                      P2         Phase 3
  Global keyboard shortcut               P2         Phase 3
  Git write operations                   P2         Phase 3
  PR and issue write actions             P2         Phase 3

**Priority definitions:**

-   P0: Required for the defined MVP.
-   P1: Important follow-up capability.
-   P2: Later enhancement.

## 18. Technical Architecture

### 18.1 Recommended stack

  Layer               Technology                   Responsibility
  ------------------- ---------------------------- ------------------------------------
  Desktop framework   Tauri 2                      macOS application shell
  Frontend            React                        UI
  Language            TypeScript                   Frontend type safety
  Styling             Tailwind CSS                 UI styling
  Backend             Rust                         Native operations and integrations
  Database            SQLite                       Local persistence
  Database access     SQLx or rusqlite             Database queries and migrations
  State management    Zustand                      Frontend state
  Validation          Zod and backend validation   Input validation
  Icons               Lucide                       Interface icons
  GitHub              REST and GraphQL APIs        Repository data
  Credentials         macOS Keychain               Secure token storage
  Local Git           Git CLI                      Read-only repository status

### 18.2 High-level architecture

``` text
DevDock macOS Application
│
├── React Frontend
│   ├── Global Dashboard
│   ├── Workspace Management
│   ├── Project Management
│   ├── Repository Views
│   ├── Pull Requests
│   ├── Issues
│   ├── Deployments
│   ├── Links & Resources
│   └── Settings
│
├── Tauri Command Bridge
│   ├── Workspace Commands
│   ├── Project Commands
│   ├── Directory Commands
│   ├── IDE Launcher
│   ├── Git Commands
│   ├── GitHub Commands
│   └── Deployment Commands
│
├── Rust Backend
│   ├── Application Services
│   ├── File System Operations
│   ├── Process Management
│   ├── Local Git Integration
│   ├── GitHub API Client
│   ├── Synchronization
│   ├── Credential Access
│   └── Input Validation
│
├── macOS Keychain
│   └── External Service Credentials
│
└── SQLite
    ├── Workspaces
    ├── Projects
    ├── Categories
    ├── IDE Configurations
    ├── GitHub Accounts
    ├── Project Repositories
    ├── Repository Cache
    ├── Pull Requests
    ├── Issues
    ├── Commits
    ├── Deployments
    ├── Project Links
    ├── Activity Logs
    └── Settings
```

### 18.3 Architecture principles

1.  Local-first application.
2.  No mandatory hosted backend.
3.  No mandatory application account.
4.  Optional GitHub connection.
5.  Core project management works offline.
6.  External data is cached locally with synchronization timestamps.
7.  Credentials are stored securely in macOS Keychain.
8.  All external-service permissions are explicit.
9.  Backend commands validate inputs and enforce safe process execution.
10. Provider integrations are modular so additional providers can be
    added later.

### 18.4 GitHub authorization and security

Use an appropriate GitHub OAuth or GitHub App authorization flow. Select
the authorization model based on the permissions and user experience
required.

Requirements:

-   Request minimum required permissions.
-   Store sensitive credentials in macOS Keychain.
-   Never store access tokens in plain text in SQLite.
-   Never embed client secrets in frontend code or the desktop binary.
-   Handle token expiration and revocation.
-   Support account disconnection.
-   Do not expose credentials to frontend components.
-   Respect private repository access and organization policies.

A local desktop app must use a secure authorization flow appropriate for
a public client. Do not assume that a packaged application can safely
conceal a client secret.

### 18.5 Synchronization strategy

-   Fetch data when a user opens a relevant repository view.
-   Provide manual refresh.
-   Cache successful responses locally.
-   Display last successful sync time.
-   Use conservative background refresh intervals.
-   Respect GitHub rate limits and retry guidance.
-   Preserve cached data when a refresh fails.
-   Avoid redundant API requests across duplicate repository
    associations.

## 19. Database Design

The database must support multiple workspaces, projects, repositories,
connected accounts, deployments, and cached external data.

### 19.1 Core tables

  Table                  Purpose
  ---------------------- -------------------------------------------
  workspaces             Workspace records
  projects               Project records
  categories             Project categories
  ide_configurations     Configured IDE applications
  connected_accounts     External account metadata
  project_repositories   Project-to-repository associations
  repository_cache       Cached repository metadata and statistics
  pull_requests          Cached pull request data
  issues                 Cached issue data
  commits                Cached commit data
  deployments            Deployment environments and records
  project_links          External project resources
  activity_logs          Project and workspace activity
  settings               Application preferences

### 19.2 Suggested initial schema

**Workspaces**

``` sql
CREATE TABLE workspaces (
    id TEXT PRIMARY KEY,
    name TEXT NOT NULL,
    description TEXT,
    icon TEXT,
    color TEXT,
    is_archived INTEGER NOT NULL DEFAULT 0,
    created_at TEXT NOT NULL,
    updated_at TEXT NOT NULL
);
```

**Projects**

``` sql
CREATE TABLE projects (
    id TEXT PRIMARY KEY,
    workspace_id TEXT NOT NULL,
    category_id TEXT,
    name TEXT NOT NULL,
    description TEXT,
    icon TEXT,
    directory TEXT,
    ide_id TEXT,
    status TEXT NOT NULL DEFAULT 'idea',
    is_favorite INTEGER NOT NULL DEFAULT 0,
    start_date TEXT,
    notes TEXT,
    created_at TEXT NOT NULL,
    updated_at TEXT NOT NULL,
    last_opened_at TEXT,
    FOREIGN KEY (workspace_id) REFERENCES workspaces(id)
);
```

**Categories**

``` sql
CREATE TABLE categories (
    id TEXT PRIMARY KEY,
    name TEXT NOT NULL,
    icon TEXT,
    created_at TEXT NOT NULL
);
```

**IDE configurations**

``` sql
CREATE TABLE ide_configurations (
    id TEXT PRIMARY KEY,
    name TEXT NOT NULL,
    application_path TEXT,
    cli_command TEXT,
    created_at TEXT NOT NULL,
    updated_at TEXT NOT NULL
);
```

**Connected accounts**

``` sql
CREATE TABLE connected_accounts (
    id TEXT PRIMARY KEY,
    provider TEXT NOT NULL,
    account_name TEXT NOT NULL,
    external_account_id TEXT,
    credential_reference TEXT NOT NULL,
    created_at TEXT NOT NULL,
    updated_at TEXT NOT NULL
);
```

The credential reference identifies a Keychain item. It must not contain
the credential itself.

**Project repositories**

``` sql
CREATE TABLE project_repositories (
    id TEXT PRIMARY KEY,
    project_id TEXT NOT NULL,
    connected_account_id TEXT,
    provider TEXT NOT NULL DEFAULT 'github',
    external_repository_id TEXT,
    owner TEXT NOT NULL,
    repository_name TEXT NOT NULL,
    repository_url TEXT NOT NULL,
    default_branch TEXT,
    is_primary INTEGER NOT NULL DEFAULT 0,
    last_synced_at TEXT,
    created_at TEXT NOT NULL,
    updated_at TEXT NOT NULL,
    FOREIGN KEY (project_id) REFERENCES projects(id),
    FOREIGN KEY (connected_account_id)
        REFERENCES connected_accounts(id)
);
```

**Repository cache**

``` sql
CREATE TABLE repository_cache (
    repository_id TEXT PRIMARY KEY,
    description TEXT,
    visibility TEXT,
    primary_language TEXT,
    stars_count INTEGER,
    forks_count INTEGER,
    open_issues_count INTEGER,
    open_pull_requests_count INTEGER,
    latest_commit_sha TEXT,
    latest_commit_message TEXT,
    last_updated_at TEXT,
    last_synced_at TEXT NOT NULL,
    FOREIGN KEY (repository_id)
        REFERENCES project_repositories(id)
);
```

**Deployments**

``` sql
CREATE TABLE deployments (
    id TEXT PRIMARY KEY,
    project_id TEXT NOT NULL,
    name TEXT NOT NULL,
    environment TEXT NOT NULL,
    provider TEXT,
    url TEXT NOT NULL,
    branch TEXT,
    status TEXT,
    last_deployed_at TEXT,
    notes TEXT,
    created_at TEXT NOT NULL,
    updated_at TEXT NOT NULL,
    FOREIGN KEY (project_id) REFERENCES projects(id)
);
```

**Project links**

``` sql
CREATE TABLE project_links (
    id TEXT PRIMARY KEY,
    project_id TEXT NOT NULL,
    title TEXT NOT NULL,
    url TEXT NOT NULL,
    type TEXT,
    description TEXT,
    icon TEXT,
    is_pinned INTEGER NOT NULL DEFAULT 0,
    created_at TEXT NOT NULL,
    FOREIGN KEY (project_id) REFERENCES projects(id)
);
```

### 19.3 Database implementation requirements

The SQL above is an initial schema proposal, not a complete production
migration.

Implementation must include:

-   Foreign key enforcement.
-   Database migrations.
-   Indexes for workspace, project, status, and repository queries.
-   Unique constraints where appropriate.
-   Safe deletion behavior.
-   Explicit cache expiration and synchronization metadata.
-   Appropriate pagination or bounded cache sizes for API data.
-   A clear strategy for deleted or disconnected external accounts.
-   No storage of raw credentials in application tables.

## 20. Non-Functional Requirements

  -----------------------------------------------------------------------
  Requirement                         Description
  ----------------------------------- -----------------------------------
  Performance                         Dashboard should load quickly with
                                      hundreds of projects.

  Offline support                     Core local features work without
                                      internet access.

  Persistence                         Local data survives application
                                      restarts.

  Security                            Credentials use macOS Keychain.

  Privacy                             No mandatory cloud account or
                                      hosted backend.

  Reliability                         Missing directories and API errors
                                      do not crash the app.

  Maintainability                     Modular frontend, backend, and
                                      provider integrations.

  Compatibility                       Support defined modern macOS
                                      versions.

  Accessibility                       Keyboard navigation and readable
                                      interface states.

  Data integrity                      External API failures do not
                                      destroy cached data.
  -----------------------------------------------------------------------

## 21. User Stories

  -----------------------------------------------------------------------
  ID                      User story              Priority
  ----------------------- ----------------------- -----------------------
  US01                    As a user, I want to    P0
                          create multiple         
                          workspaces.             

  US02                    As a user, I want to    P0
                          switch between          
                          workspaces.             

  US03                    As a user, I want to    P0
                          create projects without 
                          directories.            

  US04                    As a user, I want to    P0
                          assign project status   
                          and category.           

  US05                    As a user, I want to    P0
                          select a local project  
                          directory.              

  US06                    As a user, I want to    P0
                          choose an IDE per       
                          project.                

  US07                    As a user, I want to    P0
                          open a project in one   
                          action.                 

  US08                    As a user, I want to    P0
                          connect GitHub          
                          securely.               

  US09                    As a user, I want to    P0
                          associate multiple      
                          repositories with a     
                          project.                

  US10                    As a user, I want to    P0
                          view repository         
                          metadata and            
                          statistics.             

  US11                    As a user, I want to    P0
                          view pull requests and  
                          issues.                 

  US12                    As a user, I want to    P0
                          add deployment URLs.    

  US13                    As a user, I want to    P0
                          store project resource  
                          links.                  

  US14                    As a user, I want to    P0
                          search and filter       
                          projects.               

  US15                    As a user, I want to    P1
                          see local Git status.   

  US16                    As a user, I want to    P1
                          see recent commit       
                          history.                

  US17                    As a user, I want to    P1
                          view activity across    
                          projects.               

  US18                    As a user, I want       P1
                          workspace analytics.    

  US19                    As a user, I want       P2
                          automatic deployment    
                          synchronization.        

  US20                    As a user, I want a     P2
                          global keyboard         
                          shortcut.               
  -----------------------------------------------------------------------

## 22. MVP Acceptance Criteria

The MVP is ready for release when:

1.  Users can create, edit, archive, and switch between multiple
    workspaces.
2.  Users can create and manage projects inside workspaces.
3.  Projects support lifecycle status, category, description, icon, and
    notes.
4.  Projects can exist without a local directory or repository.
5.  Users can select and validate a local directory.
6.  Users can configure a preferred IDE.
7.  A configured project opens in the correct IDE with one action.
8.  Missing paths and unavailable IDEs produce useful errors.
9.  Users can connect and disconnect a GitHub account securely.
10. Users can associate multiple GitHub repositories with a project.
11. Users can view available repository metadata and statistics.
12. Users can view read-only pull request and issue lists.
13. Users can view recent commits where the integration supports them.
14. Users can manually register deployment environments and URLs.
15. Users can create and open custom project links.
16. GitHub data displays synchronization freshness.
17. Cached data remains available when a refresh fails or the app is
    offline.
18. Search and filters work across the relevant project collection.
19. Deleting application metadata never deletes local project files or
    remote repositories.
20. Core project management and IDE launching work without an internet
    connection.

## 23. Success Metrics

  -----------------------------------------------------------------------
  Metric                              Target
  ----------------------------------- -----------------------------------
  Project launch                      One user action after configuration

  Workspace switching                 Under 1 second under normal
                                      conditions

  Dashboard load                      Under 2 seconds for typical local
                                      datasets

  Project discovery                   Under 5 seconds for a known project

  Data persistence                    All committed local changes survive
                                      restart

  Offline project management          Fully functional

  GitHub connection                   Successful authorized connection

  Credential storage                  No plaintext token storage

  API transparency                    Last successful sync time shown for
                                      cached GitHub data
  -----------------------------------------------------------------------

Targets should be validated on supported hardware and representative
datasets. They are product goals, not guaranteed measurements.

## 24. Development Roadmap

### Phase 1 --- Foundation

-   Initialize Tauri 2.
-   Configure React and TypeScript.
-   Establish SQLite and migrations.
-   Implement workspace management.
-   Implement project CRUD.
-   Implement categories and statuses.
-   Build global and workspace dashboards.
-   Add search and filters.

### Phase 2 --- Local Development

-   Add native directory picker.
-   Implement directory validation.
-   Add IDE configuration and detection.
-   Implement safe one-click IDE launching.
-   Add Finder and Terminal actions where supported.
-   Add local Git repository detection.
-   Add read-only Git status.
-   Add favorites and recently opened projects.

### Phase 3 --- GitHub Integration

-   Implement GitHub authorization.
-   Store credentials in macOS Keychain.
-   Retrieve accessible repositories.
-   Associate repositories with projects.
-   Implement repository overview.
-   Add read-only pull request listing.
-   Add read-only issue listing.
-   Add repository statistics and recent commits.
-   Implement cache, manual refresh, and rate-limit handling.

### Phase 4 --- Deployments and Resources

-   Add deployment environment management.
-   Add production, staging, development, and preview URLs.
-   Add custom deployment environments.
-   Add custom project links.
-   Add pinned resources.
-   Add project overview integration.

### Phase 5 --- Analytics and Polish

-   Add workspace analytics.
-   Add global and project activity feeds.
-   Improve loading, empty, and error states.
-   Add dark and light themes.
-   Add performance and reliability testing.
-   Package and distribute the macOS application.

### Phase 6 --- Future Enhancements

-   Automatic deployment provider integrations.
-   GitHub webhooks.
-   PR and issue write actions.
-   Git write operations.
-   Menu bar integration.
-   Global keyboard shortcut.
-   Optional configuration backup and sync.
-   Additional Git hosting providers.

## 25. Key Product and Architecture Decisions

### 25.1 Workspace is not a security boundary

Workspace separation organizes projects and dashboards. It does not
replace access control from GitHub or other connected services.

### 25.2 One project can have multiple repositories

Do not enforce a one-to-one relationship between projects and
repositories. Frontend, backend, mobile, and infrastructure repositories
may belong to one project.

### 25.3 Deployment URL does not imply deployment health

Manually registered URLs should be labeled Configured or Unknown, not
Live. A provider integration or explicit health check is required to
verify status.

### 25.4 GitHub statistics must be transparent

Show the last successful sync time, distinguish cached data from fresh
data, and handle API limitations honestly.

### 25.5 Keep integrations modular

GitHub should be the first provider integration, but the data model
should not make GitHub the only possible Git hosting provider.
Similarly, deployment providers should be added through modular
integrations.

### 25.6 Avoid premature backend complexity

A local-first application does not need a hosted backend for its initial
feature set. Keep external-service access in a secure Rust backend
layer. Introduce a hosted service only if future requirements such as
multi-device synchronization, shared workspaces, or remote notifications
justify it.

## 26. Final Product Vision

DevDock should become the central place where a developer can manage
different workspaces, organize projects, open local code in the right
IDE, inspect GitHub activity, access deployment environments, and find
every important project resource.

**Product principle:**

> One workspace for every context. One command center for every project.

**MVP recommendation:** Prioritize workspace and project management,
reliable IDE launching, GitHub read-only integration, manual deployment
management, and project links. Add automated deployment monitoring,
write operations, and advanced analytics only after the core experience
is dependable.
