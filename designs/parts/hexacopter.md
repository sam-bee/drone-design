# Hexacopter

Use millimetres with +Z up. Centre the body at the XY origin and point the nose along −Y, between two arms. Keep the airframe fixed while the six rotors turn independently.

- Shape the body as a low hexagon, 70 mm across its corners, with a beveled underside and a raised top plate with three shallow slots.
- Space six tapered arms every 60°, starting at +X. Put each motor centre 120 mm from the origin.
- Start each motor at Z = 22 mm. Seat the two-blade propeller on top of the bell. Each propeller is 90 mm across and aligned with its arm at rest. The opposing outer tips then span 330 mm along X.
- Give the body four short landing feet, with their bottoms on Z = 0 mm.

## Rotor directions

The preview follows ArduPilot’s **Hexa X** layout. Read the table looking down from above the aircraft, with its nose pointing away from you. In the CAD coordinates, aircraft left is +X and aircraft right is −X. The battery is at the nose. [ArduPilot Hexa frame diagrams](https://ardupilot.org/copter/docs/connect-escs-and-motors.html#hexa-frames) · [ArduPilot Hexa X motor allocation](https://github.com/ArduPilot/ardupilot/blob/Copter-4.6.3/libraries/AP_Motors/AP_MotorsMatrix.cpp#L741-L751)

| Position | Left rotor | Right rotor |
| --- | --- | --- |
| Front | Clockwise | Anticlockwise |
| Middle | Anticlockwise | Clockwise |
| Rear | Clockwise | Anticlockwise |

![Rotor preview with the front-left rotor stopped, the front-right at 60 RPM and the other four at 30 RPM](../../docs/viewer/rotor-preview.webp)

Each blade’s leading edge sits higher than its trailing edge in the direction it turns. The blades twist from about 34° above the rotation plane at 12 mm from the shaft to 19° at 24 mm and 12° at 38 mm. The clockwise rotors use the mirror image of the anticlockwise blades. The pitch chosen for this model is 2 inches (50.8 mm of geometric advance per turn). Gemfan specifies this pitch for a comparable 89.5 mm three-blade propeller. The project has no measured pitch for the physical propellers. [Gemfan 3520 specifications](https://www.gemfanhobby.com/3520-hurricane-pc-3-blade-t-mount.html) · [NASA on propeller twist](https://www.grc.nasa.gov/www/k-12/airplane/propeller.html)

On a fixed-pitch hexacopter, the controller combines a total thrust request with roll, pitch and yaw torque requests to set each motor’s output. A thrust difference across the airframe can create roll or pitch. The two spin groups exert opposite reaction torques on the body. Those torques cancel when balanced, and a difference between them produces yaw. The preview lets you prescribe shaft speeds directly and inspect the motion on a fixed frame. [PX4 control allocation](https://docs.px4.io/main/en/concept/control_allocation) · [ArduPilot Hexa X motor allocation](https://github.com/ArduPilot/ardupilot/blob/Copter-4.6.3/libraries/AP_Motors/AP_MotorsMatrix.cpp#L741-L751)

## Components visible in the model

![Viewer render of the hexacopter with close-ups of the EMAX motor, strapped battery, CUAV flight controller and navigation puck](hexacopter-detail.png)

**Motors.** The packaging identifies all six as EMAX RS1606-3300KV outrunners. The 28.1 mm length runs from the mounting foot to the tip of the M5 shaft. The bell is 20.8 mm across. Openings in its crown reveal the stator forms below the propeller. A flanged hex nut, a four-lobed foot and three short leads give the motor its profile when viewed from the side. The 12 × 12 mm mounting pattern comes from EMAX. The 17 mm bell-top height and the shape of each opening are estimates from the product photos. [Project motor inventory](../../docs/hardware/motors.md) · [EMAX photos and dimensions](https://shop.emax-usa.com/collections/power-systems/products/rs1606-brushless-racing-motor)

**Flight controller.** The box photos and manual suggest a CUAV V5 Nano. Centre the 60 × 40 × 14 mm enclosure on four pads at Z = 38 mm, with its long axis pointing fore and aft. Recess the socket banks into the top, raise the three-row output header at the rear and put the USB opening on the left. The case encloses the motion sensors, compass and barometer. [CUAV V5 Nano specifications](https://doc.cuav.net/en/controller/v5-nano/v5-nano.html) · [CUAV case photograph](https://raw.githubusercontent.com/cuav/px4_user_guide/master/assets/flight_controller/cuav_v5_nano/v5_nano_01.png)

**Navigation puck.** The circular unit and its manual suggest a CUAV NEO V2 GNSS receiver and compass. Set the roughly 60 mm diameter, 16 mm tall puck on a short tail mast, centred at Y = +46 mm with its base at Z = 56 mm. Give the lid two angled indicator windows, an elongated safety button and a small head mark pointing towards the nose. [CUAV NEO V2 specifications and dimensional drawing](https://doc.cuav.net/en/gnss/neo-series/neo-v2.html)

**Battery.** The inventory records a retaining strap, power leads and an XT-family connector. The pack itself is unidentified. Use a 62 × 26 × 20 mm illustrative pack lying across the nose tray at Y = −46 mm. Rounded wrap, folded ends, a wide strap with a folded tab and a short pair of leads make it recognisable in the single-colour viewer. The pack envelope and plug shape are provisional. Its cell count, capacity and connector variant are unknown.

The airframe, propellers, component positions and supports are choices for this display model. The two CUAV identifications still need confirmation from the physical labels.

## Mass and centre of gravity

The centre of gravity is a fixed property of the assembled aircraft (independent of propeller rotation), computed at export time from the modelled component centroids and the CAD volume of the 3D-printed airframe. Weight is evaluated in standard downward gravity (`g = 9.81 m/s²`, along `−Z`).

### 3D-printed airframe material

Use **carbon-fibre reinforced PETG (PETG-CF)** for the printed airframe (body, six arms, four landing feet, nose battery tray, flight-controller pads, and tail mast). Neat PETG-CF filament has a density of **1.29 g/cm³**. Because the CAD body is currently modelled as a solid envelope rather than a hollow shell, assume an effective print fill of **50%** (perimeters plus structural infill), giving an effective bulk density of **0.645 g/cm³** across the ~128.6 cm³ printed volume (~83 g).

### Component masses

| Component | Qty | Unit mass (g) | Total mass (g) | Basis |
| --- | ---: | ---: | ---: | --- |
| 3D-printed airframe | 1 | ~83.0 | ~83.0 | Computed from CAD volume at 0.645 g/cm³ (PETG-CF, 1.29 g/cm³ × 50% fill) |
| Motors (EMAX RS1606-3300KV) | 6 | 15.8 | 94.8 | EMAX specification, excluding wires ([motor inventory](../../docs/hardware/motors.md)) |
| Propellers (90 mm 2-blade) | 6 | 1.5 | 9.0 | Estimated for 3.5-inch polycarbonate propellers with M5 nut |
| Flight controller (CUAV V5 Nano) | 1 | 50.0 | 50.0 | [CUAV V5 Nano specification](https://doc.cuav.net/en/controller/v5-nano/v5-nano.html) |
| Navigation puck (CUAV NEO V2) | 1 | 33.0 | 33.0 | [CUAV NEO V2 specification](https://doc.cuav.net/en/gnss/neo-series/neo-v2.html) |
| Battery pack (illustrative 62 × 26 × 20 mm) | 1 | 94.0 | 94.0 | Measured battery pack mass (pack dimensions remain illustrative) |

ESCs, power distribution, wiring harness, radio receiver, and fasteners are not yet modelled and are omitted from this subtotal (~364 g, ~3.57 N). Because the 94 g nose battery outweighs the 33 g tail navigation puck, the centre of gravity sits noticeably forward of the origin along `−Y`.
