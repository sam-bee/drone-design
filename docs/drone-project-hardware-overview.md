# Drone project — hardware inventory and technical overview

This document is a handover for Codex, based on the photographs of the equipment supplied by James and the initial ChatGPT assessment. It describes the hardware, likely system architecture, software ecosystem, and next steps. It is a preliminary inventory, not a verified bill of materials or a wiring specification.

## 1. Project context

James has lent or gifted a collection of electronics for building a custom, programmable drone. He has a 3D printer, can manufacture parts, and has knowledge of fluid dynamics. The collection appears to be the beginnings of a custom aircraft project rather than a complete consumer drone kit.

The particularly interesting component is the general-purpose flight controller, which can run open-source autopilot software. This makes the project suitable for mechanical design, software engineering, simulation, embedded programming and experimentation.

The equipment has been identified from photographs of the transmitter, a box of components, and the CUAV V5 Nano and NEO V2 manuals. Some labels are obscured or illegible. Specifications below are from the initial assessment and should be checked against the exact hardware revision and manufacturer documentation before use.

## 2. Hardware inventory

### 2.1 FrSky Taranis X9D Plus 2019 — radio transmitter

**Identification:** The blue handheld controller is labelled FrSky, Taranis and ACCESS. Its appearance is consistent with the Taranis X9D Plus 2019 family. The exact standard or SE variant needs confirming from the rear label.

- 2.4 GHz radio communication.
- Up to 24 channels using the FrSky ACCESS protocol, subject to receiver and configuration.
- Programmable switches, joysticks and controls.
- Originally supplied with OpenTX firmware.
- Supports telemetry from the aircraft back to the operator.

This is an enthusiast-grade transmitter intended for custom-built aircraft. A compatible onboard receiver is required; one has not yet been positively identified in the collection.

Manufacturer website: <https://www.frsky-rc.com/>

### 2.2 CUAV V5 Nano — flight controller

**Identification:** The V5 Nano manual is clearly visible, and what appears to be the controller itself is at the bottom of the box. Confirm the physical board label and revision.

The flight controller is the onboard real-time computer responsible for stabilising and controlling the aircraft. It combines motion sensors with software to estimate the aircraft's state and command actuators.

| Specification | Initial assessment |
|---|---|
| CPU | STM32F765 |
| Architecture | ARM Cortex-M7, 32-bit |
| Clock speed | 216 MHz |
| RAM | 512 KB |
| Flash | 2 MB |
| Accelerometers and gyroscopes | Three sets reported in the initial assessment; verify exact sensor configuration and revision |
| Barometer | MS5611 |
| Compass | IST8310 |
| Interfaces | UART, CAN, SPI, I²C, PWM, USB |
| Hardware standard | Pixhawk FMUv5 |
| Firmware | ArduPilot or PX4; verify supported release and hardware target |

Manufacturer documentation: <https://doc.cuav.net/en/controller/v5-nano/v5-nano.html>

### 2.3 CUAV NEO V2 — satellite navigation module

**Identification:** The circular black object on the left of the box appears to be the NEO V2. The supplied manuals explicitly identify the NEO V2 and list its features and chipsets.

The module provides geographical position, velocity and compass heading information to the autopilot. It also includes a status indicator, buzzer and physical safety switch.

| Specification | Details |
|---|---|
| GNSS chipset | u-blox NEO M8N |
| Satellite systems | GPS, GLONASS, Galileo, BeiDou; simultaneous reception subject to chipset configuration |
| Compass | IST8310 |
| RGB status light controller | NCP5623C |
| Position update rate | Up to 10 Hz |
| Horizontal accuracy | Nominally 2.5 m (initial assessment; the photographed manual describes a 3D fix rather than quantifying accuracy) |
| Operating voltage | 5 V |
| Weight | 33 g for the module, per the photographed dimensional drawing |
| Communication | UART and I²C |
| Additional features | Passive buzzer, physical safety switch, RGB indicator |

Additional information visible in the photographed manual:

- 72-channel GNSS receiver.
- Cold start: 26 s; hot start: 1.5 s; aided start: 2 s; reacquisition: 1 s (nominal manual figures).
- Operating temperature: -10 to 70 °C.
- Approximate module dimensions: 60 mm diameter, 15.8 mm height.
- Head orientation arrow marked on the housing.

Manufacturer documentation: <https://doc.cuav.net/en/gnss/neo-series/neo-v2.html>

### 2.4 EMAX Race Spec — brushless electric motors

**Identification:** Multiple red, blue and black EMAX RS-series packages appear to contain brushless motors. They may be RS2205 variants, but the exact motor model, KV rating and quantity are not reliably readable from the photographs.

These motors are typically used in small, high-performance multirotor aircraft. Each motor normally requires a compatible electronic speed controller (ESC), and the selection of propeller and battery depends on the actual motor specifications.

Before selecting parts or making performance calculations, establish:

- Exact motor model, KV rating and quantity.
- Supported battery voltage and current limits.
- Recommended propeller sizes and available thrust/current data.
- Motor mounting dimensions and mass.

### 2.5 Other components visible in the box

- Heavy-gauge red and black power cables.
- An XT-series battery connector (exact type unconfirmed).
- Various smaller wiring harnesses.
- A battery retaining strap.

Electronic speed controllers, a radio receiver, and power management electronics may also be in the box, but their presence and identity have not yet been established.

## 3. System architecture

The following is an illustrative conventional quadcopter architecture, not a decision to use four motors. The actual airframe and number of motors remain to be decided. Components shown with question marks have not yet been confirmed in the inventory.

```mermaid
flowchart TD
    TX[FrSky Taranis handheld transmitter] <-->|Radio and telemetry| RX[Compatible radio receiver?]
    RX <--> FC[CUAV V5 Nano flight controller / PX4 or ArduPilot]
    GPS[CUAV NEO V2 GNSS and compass] --> FC
    BAT[Flight battery?] --> PWR[Power distribution and regulation?]
    PWR --> FC
    FC -->|Motor commands| ESC1[ESC 1?]
    FC -->|Motor commands| ESC2[ESC 2?]
    FC -->|Motor commands| ESC3[ESC 3?]
    FC -->|Motor commands| ESC4[ESC 4?]
    PWR --> ESC1
    PWR --> ESC2
    PWR --> ESC3
    PWR --> ESC4
    ESC1 --> M1[Motor 1]
    ESC2 --> M2[Motor 2]
    ESC3 --> M3[Motor 3]
    ESC4 --> M4[Motor 4]
```

The diagram is conceptual. Signal and power distribution are deliberately simplified; it is not a pinout or electrical connection guide. Telemetry capabilities depend on the receiver and its configuration.

## 4. Software ecosystem

The V5 Nano supports two major open-source autopilot platforms, subject to checking the current board-specific firmware support.

### ArduPilot

Open-source autopilot software, primarily written in C++, supporting multirotors, fixed-wing aircraft, rovers and boats.

- Project: <https://ardupilot.org/>
- Source: <https://github.com/ArduPilot/ardupilot>

### PX4

An open-source, modular flight control platform with a substantial robotics and academic research ecosystem.

- Project: <https://px4.io/>
- Source: <https://github.com/PX4/PX4-Autopilot>

### Other relevant technologies

| Technology | Role | Reference |
|---|---|---|
| MAVLink | Communications protocol for unmanned vehicles | <https://mavlink.io/> |
| MAVSDK | Programmatic interfaces, including C++ and Python | <https://mavsdk.mavlink.io/> |
| QGroundControl | Ground control software available for Linux | <https://qgroundcontrol.com/> |
| SITL | Software-in-the-loop simulation; run autopilot software without physical flight hardware | Autopilot project documentation |
| Gazebo | Physics-based robotics simulation | <https://gazebosim.org/> |
| ROS 2 | Robotics software integration | <https://docs.ros.org/> |
| Mission Planner | Ground control and configuration software associated with ArduPilot | <https://ardupilot.org/planner/> |

There is a substantial software engineering project available here before an airframe is even built. It is possible to investigate the firmware, communication protocols, telemetry and software simulation independently of physical assembly.

## 5. Potential division of responsibilities

These are suggestions, not assigned roles or commitments.

| James's potential contribution | Project owner's potential contribution |
|---|---|
| Mechanical design | Software architecture |
| Aerodynamics | Embedded programming |
| CAD modelling | Communications protocols |
| Materials and structural analysis | Telemetry and data analysis |
| Manufacturing and 3D printing | Simulation and automated testing |
| Vibration and mechanical behaviour | Control software |

The project could be approached as a collaborative robotics and aircraft engineering project rather than simply assembling a consumer drone.

## 6. Inventory to verify

The following checklist records components whose presence or suitability has not been established. They are not necessarily missing, and the final requirements depend on the aircraft design.

- [ ] Aircraft frame / structural parts.
- [ ] Propellers.
- [ ] Electronic speed controllers (ESCs).
- [ ] Compatible FrSky radio receiver.
- [ ] LiPo flight battery.
- [ ] LiPo balance charger.
- [ ] Power distribution and voltage regulation module.
- [ ] Flight controller vibration isolation mounts.

Also confirm the identity and quantity of the motors, the physical V5 Nano and NEO V2 hardware, the transmitter variant, connector types and the supplied wiring harnesses.

Do not purchase further components until the existing collection has been inventoried. Avoid connecting batteries until the voltage requirements, polarity, connector pinouts and power arrangements have been established. Remove propellers for initial bench testing.

## 7. Recommended initial steps

1. Empty the box onto a table and arrange each component individually.
2. Photograph labels, model numbers, connectors and both sides of electronic modules where applicable.
3. Establish a proper hardware inventory, including quantities, exact models and revisions.
4. Locate the corresponding manufacturer documentation and verify compatibility.
5. Determine which aircraft configuration the collection was originally intended for and which configuration is appropriate for the new project.
6. Investigate the autopilot software, communications and simulation environment independently of airframe construction.

## 8. Handover notes for Codex

- Treat this document as preliminary project context, not as a validated specification.
- Preserve the distinction between confirmed markings, probable visual identifications, and unverified components.
- No airframe geometry, motor count, firmware choice, or final component selection is mandated by this document.
- The quadcopter diagram is an example only.
- Verify board-specific specifications, supported firmware releases and electrical interfaces against primary documentation before using them as engineering inputs.
- The original photographs are separate from this Markdown file. The file includes a textual inventory and a Mermaid diagram in place of the original interactive visual elements.

