# RMF Learning Path for New Developers

## What is RMF (Open-RMF)?

**RMF** (Robotics Middleware Framework) is an open-source platform for **multi-fleet robot management**. It enables:

- **Heterogeneous fleets**: Multiple robot types from different vendors working together
- **Traffic management**: Conflict-free navigation for multiple robots
- **Task coordination**: Centralized task allocation and scheduling
- **Infrastructure integration**: Doors, lifts, dispensers, etc.

Think of RMF as the "air traffic control" for robots in buildings.

---

## Architecture Overview

```
┌─────────────────────────────────────────────────────┐
│                  User Interface                      │
│            (Web Dashboard, Mobile App)               │
└────────────────────┬────────────────────────────────┘
                     │
┌────────────────────▼────────────────────────────────┐
│              RMF Core Services                       │
│  ┌──────────────┐  ┌──────────────┐  ┌───────────┐ │
│  │ Task Manager │  │   Traffic    │  │ Websocket │ │
│  │              │  │   Schedule   │  │    API    │ │
│  └──────────────┘  └──────────────┘  └───────────┘ │
└────────────────────┬────────────────────────────────┘
                     │
┌────────────────────▼────────────────────────────────┐
│              Fleet Adapters                          │
│  ┌──────────────┐  ┌──────────────┐  ┌───────────┐ │
│  │  Fleet A     │  │  Fleet B     │  │  Fleet C  │ │
│  │  (AGVs)      │  │  (AMRs)      │  │  (Custom) │ │
│  └──────────────┘  └──────────────┘  └───────────┘ │
└────────────────────┬────────────────────────────────┘
                     │
┌────────────────────▼────────────────────────────────┐
│         Actual Robots & Infrastructure               │
│    🤖 Robots    🚪 Doors    🛗 Lifts    📦 Items    │
└─────────────────────────────────────────────────────┘
```

---

## Package Overview (This Repository)

### Core Packages

| Package | Purpose | Difficulty |
|---------|---------|------------|
| **rmf_fleet_adapter** | Connects robot fleets to RMF | ⭐⭐⭐ Medium |
| **rmf_traffic_ros2** | Traffic scheduling & conflict prevention | ⭐⭐⭐⭐ Hard |
| **rmf_task_ros2** | Task allocation & management | ⭐⭐⭐ Medium |
| **rmf_websocket** | API for web interfaces | ⭐⭐ Easy |
| **rmf_charging_schedule** | Battery & charging management | ⭐⭐ Easy |
| **rmf_fleet_adapter_python** | Python bindings for fleet adapter | ⭐⭐ Easy |

---

## Learning Path: Step-by-Step

### Phase 1: Understanding the Basics (Week 1)
**Goal**: Understand what RMF does and how components interact

#### Start Here:
1. **Read the documentation**:
   - `README.md` (project root)
   - `docs/faq.md` (understand the "why")
   - FAQ key points:
     - RMF is **distributed** (runs across multiple machines)
     - Supports **heterogeneous** fleets (different robot types)
     - Uses **traffic schedule** for conflict prevention
     - Has **negotiation** for conflict resolution

2. **Explore the architecture**:
   ```bash
   cd /home/prdcv211/ROS2/rmf_ros2
   tree -L 2 -d  # See directory structure
   ```

3. **Key concepts to understand**:
   - **Fleet Adapter**: Bridge between RMF and your robot fleet
   - **Traffic Schedule**: Database of robot trajectories
   - **Navigation Graph**: Map representation for path planning
   - **Tasks**: Deliveries, loops, charging, etc.

#### Focus Components:
- **rmf_fleet_adapter** - Start here, it's the entry point

---

### Phase 2: Simple Example (Week 2)
**Goal**: Run and debug a simple fleet adapter

#### 1. Start with `read_only` adapter
This is the **simplest** fleet adapter. It only observes robot states.

**Key file**: `rmf_fleet_adapter/src/read_only/main.cpp`

```bash
# Build the project
./setup_clion.sh

# Study the code
code rmf_fleet_adapter/src/read_only/main.cpp
```

**What to understand**:
- How it connects to ROS2 topics
- How it receives robot states (`FleetState` messages)
- How it publishes to RMF traffic schedule

#### 2. Debug with CLion
```bash
./launch_clion.sh
# Set breakpoint at: rmf_fleet_adapter/src/read_only/main.cpp
# Step through to see initialization
```

**Debug checklist**:
- [ ] Understand `FleetAdapterNode` initialization
- [ ] See how it subscribes to `/fleet_states`
- [ ] Watch traffic schedule updates

---

### Phase 3: Full Control Adapter (Week 3-4)
**Goal**: Understand bidirectional robot control

#### 1. Study `full_control` adapter
This is the **most complete** fleet adapter. It can command robots.

**Key file**: `rmf_fleet_adapter/src/full_control/main.cpp`

**Core classes to understand** (in order):

1. **`FleetDriverRobotCommandHandle`** (line 156):
   - Controls individual robots
   - Methods:
     - `follow_new_path()` - Send path to robot
     - `dock()` - Dock at charging station
     - `update_state()` - Process robot state updates

2. **`Connections`** (line 733):
   - Manages all connections (publishers, subscribers, clients)
   - Keeps fleet adapter alive (RAII pattern)

3. **`make_fleet()`** (line 930):
   - Initializes the entire fleet adapter
   - Sets up parameters (battery, traits, graph)
   - Configures task acceptance

4. **`main()`** (line 1417):
   - Entry point
   - Creates adapter and starts it

#### 2. Study Key Interactions

**Robot State Flow**:
```
Fleet Driver → FleetState msg → fleet_state_sub callback →
  update_state() → estimate position → update traffic schedule
```

**Path Command Flow**:
```
RMF Task → follow_new_path() → PathRequest msg →
  Fleet Driver → Robot moves
```

#### 3. Hands-on Exercise
Create a simple fleet driver simulator:
```bash
# Publish fake robot states
ros2 topic pub /fleet_states rmf_fleet_msgs/msg/FleetState ...
```

Watch how `full_control` responds.

---

### Phase 4: Traffic Management (Week 5)
**Goal**: Understand traffic scheduling and conflict prevention

#### Focus: `rmf_traffic_ros2`

**Key concepts**:
1. **Traffic Schedule Database**: Central repository of robot trajectories
2. **Planner**: Path planning that avoids conflicts
3. **Negotiation**: Resolving conflicts when they occur

**Study these files**:
- `rmf_traffic_ros2/src/rmf_traffic_ros2/schedule/Node.cpp`
- Look for:
  - How schedules are stored
  - How conflicts are detected
  - How negotiations work

#### Debugging traffic:
```bash
# Watch traffic schedule updates
ros2 topic echo /rmf_traffic/schedule_updates
```

---

### Phase 5: Task Management (Week 6)
**Goal**: Understand task allocation and execution

#### Focus: `rmf_task_ros2`

**Key task types**:
- **Delivery**: Pick up and drop off items
- **Loop**: Patrol between waypoints
- **Charge**: Go to charging station
- **Clean**: Cleaning tasks

**Study**:
- How tasks are submitted (via ROS2 topics or WebSocket API)
- How task allocation works (which robot gets which task)
- How battery constraints affect allocation

---

## Quick Reference: Where to Look

### "I want to..."

#### "Integrate a new robot fleet"
→ Study `rmf_fleet_adapter/src/full_control/main.cpp`
→ Create your own fleet driver (publishes `FleetState`, listens to `PathRequest`)

#### "Understand path planning"
→ Study `rmf_traffic_ros2` and the `Planner` class
→ Look at navigation graph loading: `rmf_fleet_adapter/agv/parse_graph.hpp`

#### "Add a new task type"
→ Study `rmf_task_ros2`
→ Look at existing tasks in `full_control/main.cpp:1305-1332`

#### "Debug robot not moving"
→ Check `FleetDriverRobotCommandHandle::update_state()` (line 366)
→ Set breakpoints in `follow_new_path()` (line 200)

#### "Understand door/lift integration"
→ Study `door_supervisor/` and `lift_supervisor/`
→ See how they subscribe to door/lift requests

#### "Create a web dashboard"
→ Study `rmf_websocket`
→ Connects to WebSocket API for real-time updates

---

## Recommended Study Order

### For Backend/C++ Developers:
1. ✅ **read_only** - Simplest adapter (observer only)
2. ✅ **full_control** - Complete adapter (bidirectional control)
3. ✅ **rmf_traffic_ros2** - Traffic management
4. ✅ **rmf_task_ros2** - Task allocation
5. ⚙️ **Supervisors** (door, lift) - Infrastructure integration

### For Python Developers:
1. ✅ **rmf_fleet_adapter_python** - Python bindings
2. ✅ **rmf_websocket** - Web API
3. ⚙️ Write a simple fleet driver in Python

### For Integration Engineers:
1. ✅ **full_control** - How to integrate fleets
2. ✅ **Navigation graphs** - Map representation
3. ✅ **Launch files** - Deployment configuration
4. ⚙️ **Parameter tuning** - Vehicle traits, battery params

---

## Important Files to Bookmark

### Essential Entry Points
```
📂 rmf_fleet_adapter/
├── 📄 src/full_control/main.cpp:1417        # Main entry point
├── 📄 src/full_control/main.cpp:156         # Robot command handle
├── 📄 src/read_only/main.cpp                # Simplest example
└── 📄 include/rmf_fleet_adapter/agv/        # Public API headers

📂 rmf_traffic_ros2/
└── 📄 src/rmf_traffic_ros2/schedule/        # Traffic management

📂 rmf_task_ros2/
└── 📄 src/rmf_task_ros2/                    # Task coordination
```

### Configuration & Examples
```
📄 example_debug_params.yaml                  # Parameter examples
📄 rmf_fleet_adapter/launch/                  # Launch file examples
```

---

## Debugging Tips

### Set These Breakpoints (CLion)

#### For Understanding Initialization:
- `rmf_fleet_adapter/src/full_control/main.cpp:1417` - Entry point
- `rmf_fleet_adapter/src/full_control/main.cpp:930` - Fleet creation
- `rmf_fleet_adapter/src/full_control/main.cpp:1431` - Start adapter

#### For Understanding Robot Control:
- `rmf_fleet_adapter/src/full_control/main.cpp:200` - follow_new_path()
- `rmf_fleet_adapter/src/full_control/main.cpp:366` - update_state()
- `rmf_fleet_adapter/src/full_control/main.cpp:1383` - Fleet state callback

#### For Understanding Task Execution:
- `rmf_fleet_adapter/src/full_control/main.cpp:1325` - Task acceptance

---

## Common Patterns in the Codebase

### 1. RAII for Connection Management
```cpp
struct Connections : public std::enable_shared_from_this<Connections> {
  // Holds all subscribers, publishers, clients
  // Automatically cleaned up when destroyed
};
```

### 2. Weak Pointer Callbacks
```cpp
[w = weak_from_this()](auto msg) {
  const auto self = w.lock();
  if (!self) return;
  // Use self...
}
```
Prevents dangling references in ROS2 callbacks.

### 3. Recursive Mutex Locking
```cpp
std::unique_lock<std::recursive_mutex> _lock() {
  std::unique_lock<std::recursive_mutex> lock(_mutex, std::defer_lock);
  while (!lock.try_lock()) {
    // Intentionally busy wait
  }
  return lock;
}
```
Thread-safe state updates.

---

## Next Steps

1. **Build and run** the project:
   ```bash
   ./setup_clion.sh
   ```

2. **Start debugging** `read_only`:
   ```bash
   ./launch_clion.sh
   # Debug target: read_only
   ```

3. **Read the source code** in this order:
   - `read_only/main.cpp` (100 lines)
   - `full_control/main.cpp` (1436 lines - take your time!)
   - `FleetAdapterNode` implementations

4. **Join the community**:
   - GitHub: https://github.com/open-rmf/rmf
   - Discussions: https://github.com/open-rmf/rmf/discussions
   - Documentation: https://openrmf.readthedocs.io

---

## Additional Resources

- **Official RMF Docs**: https://openrmf.readthedocs.io
- **RMF Demos**: https://github.com/open-rmf/rmf_demos
- **Integration Guide**: Check the main RMF repository

Good luck with your RMF journey! 🚀🤖
