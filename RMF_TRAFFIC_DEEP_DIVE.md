# RMF Traffic ROS2: Complete Deep Dive
## Understanding Path Planning and Traffic Management in RMF

---

## Table of Contents
1. [Overview](#overview)
2. [Architecture](#architecture)
3. [Component Breakdown](#component-breakdown)
4. [Lifecycle: When It Starts and Ends](#lifecycle)
5. [How It Works: Step by Step](#how-it-works)
6. [Path Planning Details](#path-planning)
7. [Conflict Detection & Negotiation](#conflicts)
8. [Code Flow Diagrams](#code-flow)
9. [Debugging Guide](#debugging)

---

## Overview

**`rmf_traffic_ros2`** is the ROS2 bridge for RMF's traffic management system. It handles:

1. **Traffic Scheduling** - Maintaining a database of all robot trajectories
2. **Conflict Detection** - Finding when robot paths will collide
3. **Negotiation** - Resolving conflicts through distributed negotiation
4. **Path Planning** - Providing collision-free paths for robots

### Key Executables

| Executable | Purpose | When to Use |
|------------|---------|-------------|
| `rmf_traffic_schedule` | Central traffic database node | **Always running** - Core service |
| `rmf_traffic_schedule_monitor` | Monitors schedule health | Redundancy/monitoring |
| `rmf_traffic_blockade` | Manages temporary blockades | When blocking areas needed |
| `participant_node` | Example participant | Testing/learning |

---

## Architecture

```
┌────────────────────────────────────────────────────────────────┐
│                    RMF Traffic System                          │
└────────────────────────────────────────────────────────────────┘

┌─────────────────────────────────────────────────────────────────┐
│  rmf_traffic_schedule Node (Central Database)                   │
│                                                                  │
│  ┌──────────────┐  ┌──────────────┐  ┌────────────────────┐   │
│  │   Schedule   │  │   Conflict   │  │    Negotiation     │   │
│  │   Database   │  │   Detector   │  │     Manager        │   │
│  └──────┬───────┘  └──────┬───────┘  └────────┬───────────┘   │
│         │                  │                    │                │
└─────────┼──────────────────┼────────────────────┼───────────────┘
          │                  │                    │
     [Itinerary           [Conflict            [Negotiation
      Updates]             Checks]              Messages]
          │                  │                    │
┌─────────▼──────────────────▼────────────────────▼───────────────┐
│           Fleet Adapters (Participants)                          │
│                                                                  │
│  ┌──────────┐    ┌──────────┐    ┌──────────┐                  │
│  │ Writer   │    │  Mirror  │    │Negotiator│                  │
│  │(Publish  │    │(Subscribe│    │(Resolve  │                  │
│  │ Routes)  │    │ Updates) │    │Conflicts)│                  │
│  └──────────┘    └──────────┘    └──────────┘                  │
└─────────────────────────────────────────────────────────────────┘
          │                  │                    │
     [Plan Path]        [Check Path]         [Replan]
          │                  │                    │
          ▼                  ▼                    ▼
    ┌─────────────────────────────────────────────────┐
    │             Actual Robots                        │
    └─────────────────────────────────────────────────┘
```

---

## Component Breakdown

### 1. Schedule Node (`rmf_traffic_schedule`)

**File**: `src/rmf_traffic_schedule/main.cpp`

**Entry Point**:
```cpp
int main(int argc, char* argv[])
{
  rclcpp::init(argc, argv);
  const auto node = rmf_traffic_ros2::schedule::make_node(); // Line 26
  rclcpp::spin(node);
  rclcpp::shutdown();
}
```

**What It Does**:
- **Centralizes** all robot trajectory data
- **Detects** conflicts between robots
- **Coordinates** negotiations to resolve conflicts
- **Publishes** schedule updates to all participants

**Core Class**: `ScheduleNode` (`src/rmf_traffic_ros2/schedule/Node.cpp`)

---

### 2. Core Components Inside ScheduleNode

#### A. Traffic Schedule Database

**Location**: `Node.cpp:247` - `database` member variable

```cpp
std::shared_ptr<rmf_traffic::schedule::Database> database;
```

**Purpose**:
- Stores **all robot itineraries** (planned paths)
- Tracks **versions** for synchronization
- Provides **query interface** for path lookups

**Key Operations**:
- `database->set()` - Set a robot's complete itinerary
- `database->extend()` - Add routes to existing itinerary
- `database->delay()` - Update timing due to delays
- `database->clear()` - Remove robot's itinerary
- `database->reached()` - Mark checkpoints as reached

#### B. Participant Registry

**Location**: `Node.cpp:265-268`

**Purpose**:
- **Register** robots (participants) in the system
- Assign unique **participant IDs**
- Persist participant info to disk (`.rmf_schedule_node.yaml`)

**Services**:
- `/rmf_traffic/register_participant` - Register new robot
- `/rmf_traffic/unregister_participant` - Remove robot

#### C. Conflict Checker (Background Thread)

**Location**: `Node.cpp:472-621` - `conflict_check_thread`

**Key Code**:
```cpp
conflict_check_thread = std::thread([&]() {
  rmf_traffic::schedule::Mirror mirror;
  while (rclcpp::ok() && !conflict_check_quit) {
    // 1. Wait for database updates
    // 2. Sync mirror with database
    // 3. Check for conflicts
    // 4. Start negotiations if conflicts found
  }
});
```

**How It Works**:
1. **Runs continuously** in background
2. Maintains a **local mirror** of schedule
3. **Detects conflicts** using `rmf_traffic::DetectConflict::between()`
4. **Triggers negotiations** when conflicts found

#### D. Negotiation Manager

**Location**: `Node.cpp:536` - `active_conflicts` member

**Purpose**:
- Track **ongoing negotiations**
- Receive **proposals** from robots
- **Evaluate** and choose best solution
- **Publish conclusions**

**Message Flow**:
```
Conflict Detected → ConflictNotice published
    ↓
Participants send ConflictProposal
    ↓
ScheduleNode evaluates (QuickestFinishEvaluator)
    ↓
ConflictConclusion published
    ↓
Participants acknowledge (ConflictAck)
```

#### E. Query & Mirror System

**Location**: `Node.cpp:712-776` - Query registration

**Purpose**:
- Let participants **subscribe** to specific schedule regions
- **Efficiently push updates** only when relevant
- Support **incremental updates** (patches)

**Topics Created**:
- `/rmf_traffic/mirror_update_<query_id>` - Updates for specific query

---

## Lifecycle: When It Starts and Ends

### Startup Sequence

#### 1. **Main Entry** (`main.cpp:22-39`)
```cpp
rclcpp::init(argc, argv);
const auto node = rmf_traffic_ros2::schedule::make_node();
```

#### 2. **Node Construction** (`Node.cpp:199-223`)
```cpp
ScheduleNode::ScheduleNode(const rclcpp::NodeOptions& options)
: ScheduleNode(
    std::make_shared<rmf_traffic::schedule::Database>(),
    QueryMap(),
    options)
{
  setup(QueryMap());  // Automatic setup
}
```

#### 3. **Setup Phase** (`Node.cpp:249-290`)

**Order of Initialization**:
```cpp
void ScheduleNode::setup(const QueryMap& queries)
{
  // Step 1: Load participant registry from disk
  participant_registry = std::make_shared<ParticipantRegistry>(...);

  // Step 2: Setup redundancy (heartbeat, startup broadcast)
  setup_redundancy();

  // Step 3: Setup query services
  setup_query_services();

  // Step 4: Setup participant registration services
  setup_participant_services();

  // Step 5: Setup itinerary update topics
  setup_itinerary_topics();

  // Step 6: Setup conflict detection and negotiation
  setup_conflict_topics_and_thread();

  // Step 7: Setup periodic cleanup
  setup_cull_timer();
}
```

#### 4. **Services & Topics Created**

**Services** (`Node.cpp:293-341`):
```
/rmf_traffic/register_query
/rmf_traffic/register_participant
/rmf_traffic/unregister_participant
/rmf_traffic/request_changes
```

**Subscribers** (`Node.cpp:344-395`):
```
/rmf_traffic/itinerary_set        - Full itinerary replacement
/rmf_traffic/itinerary_extend     - Add routes
/rmf_traffic/itinerary_delay      - Report delays
/rmf_traffic/itinerary_reached    - Checkpoint progress
/rmf_traffic/itinerary_clear      - Clear itinerary
```

**Publishers** (`Node.cpp:398-463`):
```
/rmf_traffic/schedule_inconsistency  - Inconsistency warnings
/rmf_traffic/negotiation_notice      - Conflict announcements
/rmf_traffic/negotiation_conclusion  - Negotiation results
/rmf_traffic/negotiation_states      - Current negotiations
```

#### 5. **Background Threads Started** (`Node.cpp:472`)
```cpp
conflict_check_thread = std::thread([&]() { ... });
```

#### 6. **Timers Started**
- **Mirror update timer**: 10ms (`Node.cpp:177`)
- **Query cleanup timer**: 5 minutes (`Node.cpp:141`)
- **Cull timer**: 1 minute (`Node.cpp:628`)

### Running State

Once started, the node:
1. **Listens** for itinerary updates from participants
2. **Detects** conflicts in background thread
3. **Coordinates** negotiations
4. **Publishes** schedule updates to mirrors
5. **Cleans up** old data periodically

### Shutdown Sequence

#### 1. **Signal Received** (Ctrl+C or SIGTERM)
```cpp
// main.cpp:38
rclcpp::shutdown();
```

#### 2. **Conflict Thread Stops** (`Node.cpp:241-246`)
```cpp
~ScheduleNode()
{
  conflict_check_quit = true;
  if (conflict_check_thread.joinable())
    conflict_check_thread.join();
}
```

#### 3. **Cleanup**
- All timers stopped
- Subscriptions/publishers destroyed
- Database persisted (via participant registry)

---

## How It Works: Step-by-Step

### Scenario: Robot Joins System and Plans Path

#### Step 1: Robot Registers
**Participant calls**: `/rmf_traffic/register_participant` service

**Code**: `Node.cpp:912-955`
```cpp
void ScheduleNode::register_participant(...)
{
  const auto registration = participant_registry
    ->add_or_retrieve_participant(description);

  response->participant_id = registration.id();
  broadcast_participants();  // Notify others
}
```

**Result**: Robot gets unique ID (e.g., `42`)

---

#### Step 2: Robot Plans Path Using Planner

**Not in rmf_traffic_ros2** - This happens in `rmf_traffic` library

**Conceptually**:
```cpp
rmf_traffic::agv::Planner planner(graph, traits);
auto plan = planner.plan(start, goal);  // Considers schedule
```

The planner:
1. Queries current schedule
2. Finds path that avoids conflicts
3. Returns timestamped trajectory

---

#### Step 3: Robot Publishes Itinerary

**Participant publishes to**: `/rmf_traffic/itinerary_set`

**Schedule Node receives**: `Node.cpp:1089-1111`
```cpp
void ScheduleNode::itinerary_set(const ItinerarySet& set)
{
  std::unique_lock<std::mutex> lock(database_mutex);
  database->set(
    set.participant,
    set.plan,
    convert(set.itinerary),
    set.storage_base,
    set.itinerary_version);

  // Check for conflicts
  active_conflicts.check(set.participant, set.itinerary_version);
}
```

**Database updated** with new trajectory

---

#### Step 4: Conflict Detection

**Background thread** (`Node.cpp:479-621`) checks:

```cpp
while (rclcpp::ok() && !conflict_check_quit) {
  // Wait for database update
  conflict_check_cv.wait_for(lock, 100ms, [&]() {
    return database->latest_version() > mirror.latest_version();
  });

  // Sync mirror
  mirror.update(*next_patch);

  // Get what changed
  view_changes = database->query(query_all, last_checked_version);

  // Check for conflicts
  auto conflicts = get_conflicts(view_changes, mirror);

  // Start negotiations if needed
  for (const auto& conflict : conflicts) {
    const auto new_negotiation = active_conflicts.insert(conflict, ...);
    if (new_negotiation) {
      ConflictNotice msg;
      msg.conflict_version = new_negotiation->first;
      conflict_notice_pub->publish(msg);  // NOTIFY ROBOTS!
    }
  }
}
```

**get_conflicts()** (`Node.cpp:78-149`):
```cpp
std::vector<ConflictSet> get_conflicts(...)
{
  for each participant:
    for each route in participant:
      for each changed route:
        // Check same map
        if (route->map() != changed_route->map())
          continue;

        // Check dependencies
        if (has_dependencies)
          continue;

        // ACTUAL CONFLICT CHECK
        const auto found_conflict = rmf_traffic::DetectConflict::between(
          profile1, trajectory1,
          profile2, trajectory2);

        if (found_conflict.has_value()) {
          conflicts.push_back({participant1, participant2});
        }
}
```

---

#### Step 5: Negotiation (If Conflict Found)

**Schedule Node publishes**: `ConflictNotice` (`Node.cpp:610-618`)

**Participants receive notice**:
1. Each participant **proposes alternative paths**
2. Publishes to `/rmf_traffic/negotiation_proposal`

**Schedule Node receives proposals** (`Node.cpp:1457-1550`):
```cpp
void ScheduleNode::receive_proposal(const ConflictProposal& msg)
{
  auto& negotiation = room.negotiation;

  // Submit proposal to negotiation table
  table->submit(msg.plan_id, convert(msg.itinerary), msg.proposal_version);

  if (negotiation.ready()) {
    // All proposals received - evaluate!
    const auto choose = negotiation.evaluate(QuickestFinishEvaluator());

    // Publish conclusion
    ConflictConclusion conclusion;
    conclusion.conflict_version = msg.conflict_version;
    conclusion.resolved = true;
    conclusion.table = convert(choose->sequence());
    conflict_conclusion_pub->publish(conclusion);
  }
}
```

**Evaluation**: `QuickestFinishEvaluator` picks proposal that finishes earliest

**Conclusion published**: Winning proposal announced to all participants

---

#### Step 6: Mirror Updates

**Every 10ms** (`Node.cpp:177-178`):
```cpp
mirror_update_timer = create_wall_timer(10ms, [this]() {
  this->update_mirrors();
});
```

**update_mirrors()** (`Node.cpp:1290-1341`):
```cpp
void ScheduleNode::update_mirrors()
{
  for (auto& [query_id, query_info] : registered_queries) {
    if (query_info.last_checked_version == database->latest_version())
      continue;  // No updates needed

    // Get changes since last update
    const auto patch = database->changes(
      query_info.query,
      query_info.last_sent_version);

    if (patch.size() > 0) {
      // Publish update
      MirrorUpdate msg;
      msg.database_version = database->latest_version();
      msg.patch = convert(patch);
      publisher->publish(msg);

      query_info.last_sent_version = database->latest_version();
    }
  }

  // Wake up conflict checker
  conflict_check_cv.notify_all();
}
```

**Participants** receive updates on their query topics and update local mirrors

---

## Path Planning Details

### Where Path Planning Happens

**NOT in `rmf_traffic_ros2`** - Path planning is in `rmf_traffic` library!

`rmf_traffic_ros2` provides:
- **Schedule database** (obstacles to avoid)
- **ROS2 interface** to access schedule

### Path Planning Flow

```
Fleet Adapter (rmf_fleet_adapter)
    ↓
Uses: rmf_traffic::agv::Planner
    ↓
Queries: rmf_traffic::schedule::Database (via ROS2)
    ↓
Plans: Collision-free path
    ↓
Publishes: Itinerary to rmf_traffic_schedule
```

### Example: Using the Planner

**In fleet adapter** (`rmf_fleet_adapter`):
```cpp
// Create planner
auto planner = std::make_shared<rmf_traffic::agv::Planner>(
  rmf_traffic::agv::Planner::Configuration(graph, traits),
  rmf_traffic::agv::Planner::Options(nullptr)  // or validator
);

// Plan with schedule awareness
auto plan = planner->plan(start_set, goal);

// plan contains:
// - Waypoints with timestamps
// - Routes (trajectories on map)
// - Total cost/duration
```

**The planner**:
1. Uses **A*** search on navigation graph
2. **Avoids** trajectories already in schedule
3. **Considers** vehicle dynamics (speed, acceleration)
4. **Optimizes** for quickest finish time

---

## Conflict Detection & Negotiation

### Conflict Detection Algorithm

**Function**: `get_conflicts()` (`Node.cpp:78-149`)

**Algorithm**:
```
FOR each existing participant P1:
  FOR each route R1 in P1's itinerary:
    FOR each newly changed participant P2:
      FOR each route R2 in P2's itinerary:

        // Filter checks
        IF R1.map != R2.map: SKIP
        IF R1 ignores P2: SKIP
        IF R2 ignores P1: SKIP
        IF dependencies exist: SKIP

        // Actual collision check
        conflict = DetectConflict::between(
          P1.profile, R1.trajectory,
          P2.profile, R2.trajectory
        )

        IF conflict exists:
          ADD {P1, P2} to conflicts
```

**DetectConflict::between()** (in `rmf_traffic`):
- Checks if robot **footprints** overlap in **space and time**
- Uses **FCL** (Flexible Collision Library) internally
- Returns `std::optional<Conflict>` with details

### Negotiation Protocol

#### Phase 1: Notice
**Schedule Node** detects conflict → publishes `ConflictNotice`

```
ConflictNotice {
  conflict_version: 123
  participants: [42, 87, 99]  // All involved robots
}
```

#### Phase 2: Proposals
Each participant generates **alternative itineraries**:

```cpp
// Participant logic (in fleet adapter)
void on_conflict_notice(ConflictNotice msg) {
  // Replan with different constraints
  auto alt_plan1 = planner->plan(start, goal, avoid_lanes);
  auto alt_plan2 = planner->plan(start, goal, wait_at_waypoint);

  // Submit proposals
  ConflictProposal proposal;
  proposal.conflict_version = msg.conflict_version;
  proposal.for_participant = my_id;
  proposal.itinerary = convert(alt_plan1);
  proposal_pub->publish(proposal);
}
```

#### Phase 3: Evaluation
**Schedule Node** evaluates all proposals:

```cpp
if (negotiation.ready()) {  // All proposals received
  const auto best = negotiation.evaluate(QuickestFinishEvaluator());
  // QuickestFinishEvaluator picks combination that finishes earliest
}
```

**Evaluator options**:
- `QuickestFinishEvaluator` - Minimize latest finish time
- Custom evaluators possible

#### Phase 4: Conclusion
```
ConflictConclusion {
  conflict_version: 123
  resolved: true
  table: [
    {participant: 42, version: 5},  // Use proposal version 5 from robot 42
    {participant: 87, version: 3},  // Use proposal version 3 from robot 87
    {participant: 99, version: 1}
  ]
}
```

#### Phase 5: Acknowledgment
Participants update itineraries and send `ConflictAck`

---

## Code Flow Diagrams

### Robot Registration Flow

```
Fleet Adapter                  ScheduleNode
    │                              │
    │  register_participant()      │
    ├─────────────────────────────>│
    │                              │
    │                         register_participant()
    │                         (Node.cpp:912)
    │                              │
    │                         participant_registry->
    │                         add_or_retrieve_participant()
    │                              │
    │                         Assign ID (e.g., 42)
    │                              │
    │                         broadcast_participants()
    │                              │
    │  Response: ID=42             │
    │<─────────────────────────────┤
    │                              │
```

### Itinerary Update Flow

```
Fleet Adapter              ScheduleNode              Conflict Thread
    │                          │                          │
    │ Publish ItinerarySet     │                          │
    ├─────────────────────────>│                          │
    │                          │                          │
    │                    itinerary_set()                  │
    │                    (Node.cpp:1089)                  │
    │                          │                          │
    │                    database->set()                  │
    │                    (update database)                │
    │                          │                          │
    │                          │  conflict_check_cv       │
    │                          │  .notify_all()           │
    │                          ├─────────────────────────>│
    │                          │                          │
    │                          │                   Wake up thread
    │                          │                          │
    │                          │                   mirror.update()
    │                          │                          │
    │                          │                   get_conflicts()
    │                          │                          │
    │                          │                   IF conflict:
    │                          │  ConflictNotice          │
    │<─────────────────────────┼──────────────────────────┤
    │                          │                          │
```

### Negotiation Flow

```
Robot A          Robot B          ScheduleNode         Conflict Thread
  │                │                   │                      │
  │                │                   │              Detect conflict
  │                │                   │              between A & B
  │                │                   │                      │
  │                │   ConflictNotice  │                      │
  │<───────────────┼───────────────────┼──────────────────────┤
  │                │                   │                      │
  │ Generate       │ Generate          │                      │
  │ alt plans      │ alt plans         │                      │
  │                │                   │                      │
  │ ConflictProposal                   │                      │
  ├────────────────┼──────────────────>│                      │
  │                │                   │                      │
  │                │ ConflictProposal  │                      │
  │                ├──────────────────>│                      │
  │                │                   │                      │
  │                │         receive_proposal()               │
  │                │         (Node.cpp:1457)                  │
  │                │                   │                      │
  │                │         negotiation.evaluate()           │
  │                │         (QuickestFinishEvaluator)        │
  │                │                   │                      │
  │                │  ConflictConclusion                      │
  │<───────────────┼───────────────────┤                      │
  │                │                   │                      │
  │ Update         │ Update            │                      │
  │ itinerary      │ itinerary         │                      │
  │                │                   │                      │
  │ ConflictAck    │                   │                      │
  ├────────────────┼──────────────────>│                      │
  │                │  ConflictAck      │                      │
  │                ├──────────────────>│                      │
  │                │                   │                      │
```

---

## Debugging Guide

### Key Breakpoints in CLion

#### Understanding Startup
```
src/rmf_traffic_schedule/main.cpp:26   - Entry point
src/rmf_traffic_ros2/schedule/Node.cpp:249  - setup() begins
src/rmf_traffic_ros2/schedule/Node.cpp:407  - Conflict thread starts
```

#### Understanding Registration
```
Node.cpp:912  - register_participant() entry
Node.cpp:922  - Participant ID assignment
Node.cpp:943  - broadcast_participants()
```

#### Understanding Itinerary Updates
```
Node.cpp:1089  - itinerary_set() entry
Node.cpp:1095  - database->set() call
Node.cpp:1105  - active_conflicts.check()
```

#### Understanding Conflict Detection
```
Node.cpp:479   - Conflict thread main loop
Node.cpp:550   - get_conflicts() call
Node.cpp:137   - DetectConflict::between()
Node.cpp:594   - active_conflicts.insert()
Node.cpp:617   - Publish ConflictNotice
```

#### Understanding Negotiation
```
Node.cpp:1457  - receive_proposal() entry
Node.cpp:1491  - table->submit()
Node.cpp:1504  - negotiation.ready() check
Node.cpp:1509  - negotiation.evaluate()
Node.cpp:1528  - Publish ConflictConclusion
```

### Debug Topics to Monitor

```bash
# Watch for conflicts
ros2 topic echo /rmf_traffic/negotiation_notice

# Watch negotiations
ros2 topic echo /rmf_traffic/negotiation_states

# Watch itinerary updates
ros2 topic echo /rmf_traffic/itinerary_set

# Watch schedule updates (for specific query)
ros2 topic echo /rmf_traffic/mirror_update_0
```

### Debug Services to Call

```bash
# Register a test participant
ros2 service call /rmf_traffic/register_participant \
  rmf_traffic_msgs/srv/RegisterParticipant \
  "{description: {name: 'test_robot', owner: 'test_fleet'}}"

# Query schedule changes
ros2 service call /rmf_traffic/request_changes \
  rmf_traffic_msgs/srv/RequestChanges \
  "{query_id: 0, version: 0, full_update: true}"
```

### Common Debug Scenarios

#### "My robot's path is not in the schedule"
1. **Check**: Is participant registered?
   ```bash
   ros2 topic echo /rmf_traffic/participants_info
   ```
2. **Breakpoint**: `Node.cpp:1089` (itinerary_set)
3. **Verify**: `database->set()` is called
4. **Check**: No exceptions thrown

#### "Conflicts not being detected"
1. **Breakpoint**: `Node.cpp:550` (get_conflicts)
2. **Check**: `view_changes` contains your robot
3. **Step through**: Collision check logic
4. **Verify**: Robot footprints actually overlap

#### "Negotiation not resolving"
1. **Check**: Are all participants sending proposals?
   ```bash
   ros2 topic echo /rmf_traffic/negotiation_proposal
   ```
2. **Breakpoint**: `Node.cpp:1504` (negotiation.ready())
3. **Check**: `negotiation.complete()` state

---

## Summary: The Big Picture

### When Schedule Node Starts:
1. Create database
2. Load participant registry from disk
3. Start services (registration, queries)
4. Start topics (itinerary updates, conflicts)
5. **Start conflict detection thread** (runs forever)
6. Start periodic timers (mirror updates, cleanup)

### During Operation:
1. **Robots register** → Get participant IDs
2. **Robots plan paths** → Query schedule via mirror
3. **Robots publish itineraries** → Database updated
4. **Conflict thread wakes up** → Checks for collisions
5. **If conflict found** → Negotiation starts
6. **Participants propose** → Alternatives evaluated
7. **Best solution chosen** → Conclusion published
8. **Robots update** → Acknowledge completion

### When It Ends:
1. SIGINT/SIGTERM received
2. `conflict_check_quit = true`
3. Conflict thread joins
4. ROS2 shutdown
5. Database persisted to disk

---

## Next Steps

1. **Run the schedule node**:
   ```bash
   ros2 run rmf_traffic_ros2 rmf_traffic_schedule
   ```

2. **Launch CLion debugger**:
   - Set breakpoint at `main.cpp:26`
   - Set breakpoint at `Node.cpp:479` (conflict thread)
   - Step through startup sequence

3. **Study the negotiation**:
   - Read `NegotiationRoom.hpp`
   - Understand `rmf_traffic::schedule::Negotiation`
   - Trace a complete negotiation cycle

4. **Experiment**:
   - Create simple participants
   - Publish conflicting itineraries
   - Watch negotiations resolve

---

**Key Files to Master**:
1. `src/rmf_traffic_schedule/main.cpp` - Entry point
2. `src/rmf_traffic_ros2/schedule/Node.cpp` - Core logic
3. `src/rmf_traffic_ros2/schedule/internal_Node.hpp` - Class definition
4. `src/rmf_traffic_ros2/schedule/NegotiationRoom.cpp` - Negotiation handling

Happy debugging! 🚀
