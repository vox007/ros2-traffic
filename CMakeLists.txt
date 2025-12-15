cmake_minimum_required(VERSION 3.5)
project(rmf_ros2_workspace)

# Set C++ standard
set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)

# Enable debug symbols
set(CMAKE_BUILD_TYPE Debug)
set(CMAKE_CXX_FLAGS_DEBUG "${CMAKE_CXX_FLAGS_DEBUG} -g -O0")

# Find ROS 2
find_package(ament_cmake REQUIRED)

# Add all package subdirectories
add_subdirectory(rmf_fleet_adapter)
add_subdirectory(rmf_fleet_adapter_python)
add_subdirectory(rmf_task_ros2)
add_subdirectory(rmf_traffic_ros2)
add_subdirectory(rmf_websocket)
add_subdirectory(rmf_charging_schedule)

ament_package()
