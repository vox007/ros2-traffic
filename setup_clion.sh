#!/bin/bash
# Setup script for CLion to properly configure ROS2 environment

# Source ROS2 Humble
source /opt/ros/humble/setup.bash

# Set environment variables for CLion
export CMAKE_PREFIX_PATH=/opt/ros/humble:$CMAKE_PREFIX_PATH
export AMENT_PREFIX_PATH=/opt/ros/humble
export COLCON_PREFIX_PATH=/opt/ros/humble

# Build the workspace with debug symbols
cd /home/prdcv211/ROS2/rmf_ros2
colcon build --cmake-args -DCMAKE_BUILD_TYPE=Debug -DCMAKE_EXPORT_COMPILE_COMMANDS=ON

echo "Build complete. You can now open CLion."
echo "To launch CLion with ROS2 environment:"
echo "source /opt/ros/humble/setup.bash && source install/setup.bash && clion.sh"
