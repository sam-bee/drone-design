# Hexacopter

Use millimetres with +Z up. Centre the body at the XY origin and point the nose along −Y, between two arms. Keep the airframe fixed in the CAD assembly while the six rotors turn independently.

This CAD model is a simplified digital representation of the physical aircraft James is engineering for visualisation, physics simulation and flight control development. Exact structural geometry, shell thickness, materials and reinforcement will be refined as the physical design develops.

## Geometry

- Retain the symmetrical six-rotor hexacopter layout with fixed vertical rotor axes at 60° intervals, starting at +X.
- Use 4-inch (**101.6 mm** diameter, **50.8 mm** radius) two-blade propellers, aligned with each arm at rest.
- Space adjacent rotor centres at **1.59 × propeller diameter** (**161.544 mm**). On a regular hexagon this equals the motor circle radius, giving **323.088 mm** (~323 mm) between opposing motor centres and ~59.9 mm clearance between adjacent blade tips.
- Overall aircraft span across opposing outer propeller tips is **424.688 mm** (~425 mm) along X.
- Each arm terminates in a provisional 22 mm motor mount pad (just enclosing the 20.8 mm motor bell and 12 × 12 mm M2 bolt pattern), giving a chassis span excluding propellers of ~345 mm along X (~302 mm along Y; James’s target chassis span is ~330 mm excluding propellers).

## Airframe (provisional monocoque representation)

- Model the chassis as a lightweight, single-piece, 3D-printed **monocoque** integrating the central fuselage and six streamlined arms with smooth transitions between the central waist and each arm boom.
- Shape the base of the central hub as a **regular hexagon** (`66 mm` circumradius, `~114 mm` across flats, `132 mm` across opposing vertices, provisional; sized to enclose the `85 × 56 mm` companion computer while leaving `~45 mm` radial clearance at the vertices to the inner propeller tips), aligned with its six vertices pointing along the arms and its six flat faces holding wide arched side openings so internal electronics remain visible, cooled, and port-accessible.
- Form the **undercarriage** as **one continuous flat piece** on **`Z = 32 mm`** spanning the regular-hexagon hub base and the flat undersides of all six arms out to the six motor pods (with smooth concave arm-root fillets and sculpted dorsal arm spines rising above the flat plate).
- Sling the **Tattu 4S 1800 mAh 75C (202 g)** battery pack (`106 × 36 × 25 mm`) cleanly fore-aft underneath the continuous flat hexagonal undercarriage (`Z = 6..31 mm` with `6 mm` ground clearance, fitting fully within the `~114 mm` regular-hexagon across-flats footprint), retained by twin Velcro straps passing through belly slots (`Y = ±22 mm`).
- Provide four internal vertical levels centred on the XY origin above the flat undercarriage to keep the centre of gravity low and balanced, lofting smoothly from the regular-hexagon waist up into the circular GNSS crown:
  - **Level 1 (Z = 35 mm belly deck top):** Walksnail Ascent Lite VTX centred at `[0, 0, 35] mm` (routing its 5.8 GHz IPEX-1 dipole antenna cleanly past the rear receiver and beneath Level 2 out through the rear `+Y` window), rear FrSky R-XSR receiver (`[0, +35, 35] mm`, provisional) with its 90° V-diversity whip antennas exiting `+Y`, and a flush `−X` ventral aperture (`[−38.5, 0, 32] mm`, provisional, rotated 90° along Y) seating the downward-facing MTF-01P optical flow & LiDAR module coplanar with the flat undercarriage while clearing the underslung battery’s `42°` FOV cone by `~9 mm`.
  - **Level 2 (Z = 52 mm deck top):** companion-computer deck tied into all six hexagonal corner ribs (with a `−X` side shelf suspending the four MTF-01P mounting bosses), holding the **Radxa ROCK 5C** (`85 × 56 mm`) fore-aft with its RJ45 + 4× USB-A bank accessible through the flat rear (`+Y`) arched opening and its USB-C / HDMI / 40-pin GPIO edges accessible through the side bays.
  - **Level 3 (Z = 74.5 mm deck top):** flight-controller deck tied into all six hexagonal corner ribs, seated cleanly above the ROCK 5C’s stacked rear I/O ports with open airflow headroom above the RK3588S2 SoC.
  - **Level 4 (Z = 96 mm crown top):** upper domed circular canopy collar cradling the navigation puck with unobstructed sky view and vertical separation above the battery, VTX, companion computer and wiring.
- Form twin sculpted monocoque nose cheeks emerging from the flat front (`−Y`) hexagonal face around the arched opening to cradle the forward-facing Walksnail Ascent Lite micro FPV camera (`[0, −57, 41] mm`, provisional).
- Blend six integrated landing legs smoothly downward from the flat arm undersides just outside the hexagon vertices (`r = 68 mm`) to flat pads on **Z = 0 mm** (`r = 78 mm`, provisional), keeping the central hexagonal underside unbroken and framing the underslung Tattu 4S 1800 mAh battery with ≥ 11 mm clearance.
- Seat each motor directly atop the `6 mm` motor pod above the flat `Z = 32 mm` undercarriage (**Z = 38 mm**, provisional) and seat the propeller at **Z = 56 mm** (above the 17 mm bell).

## Rotor directions

The preview follows ArduPilot’s **Hexa X** layout (matching PX4 Generic Hexarotor X `6001_hexa_x` motor positions and spin directions). Read the table looking down from above the aircraft, with its nose pointing away from you. In the CAD coordinates, aircraft left is +X and aircraft right is −X. [ArduPilot Hexa frame diagrams](https://ardupilot.org/copter/docs/connect-escs-and-motors.html#hexa-frames) · [ArduPilot Hexa X motor allocation](https://github.com/ArduPilot/ardupilot/blob/Copter-4.6.3/libraries/AP_Motors/AP_MotorsMatrix.cpp#L741-L751)

| Position | Left rotor | Right rotor |
| --- | --- | --- |
| Front | Clockwise | Anticlockwise |
| Middle | Anticlockwise | Clockwise |
| Rear | Clockwise | Anticlockwise |

Each blade’s leading edge sits higher than its trailing edge in the direction it turns. The clockwise rotors use the mirror image of the anticlockwise blades. The provisional blade pitch remains 2 inches (50.8 mm of geometric advance per turn), as the project has no measured pitch for the physical 4-inch propellers. [NASA on propeller twist](https://www.grc.nasa.gov/www/k-12/airplane/propeller.html)

On a fixed-pitch hexacopter, the controller combines a total thrust request with roll, pitch and yaw torque requests to set each motor’s output. A thrust difference across the airframe can create roll or pitch. The two spin groups exert opposite reaction torques on the body. Those torques cancel when balanced, and a difference between them produces yaw. [PX4 control allocation](https://docs.px4.io/main/en/concept/control_allocation)

## Components visible in the model

**Motors.** The packaging identifies all six as EMAX RS1606-3300KV outrunners (supported propeller diameter 3–4 in). The 28.1 mm length runs from the mounting foot to the tip of the M5 shaft. The bell is 20.8 mm across. Openings in its crown reveal the stator forms below the propeller. A flanged hex nut, a four-lobed foot and three short leads give the motor its profile when viewed from the side. The 12 × 12 mm mounting pattern comes from EMAX. The 17 mm bell-top height and the shape of each opening are estimates from the product photos. [Project motor inventory](../../docs/hardware/motors.md) · [EMAX photos and dimensions](https://shop.emax-usa.com/collections/power-systems/products/rs1606-brushless-racing-motor)

**Flight controller.** The box photos and manual suggest a CUAV V5 Nano. Seat the 60 × 40 × 14 mm enclosure centrally on the Level 3 deck (`[0, 0, 74.5] mm`, provisional), with its long axis pointing fore and aft (orientation mark toward −Y). The case encloses the motion sensors, compass and barometer. [CUAV V5 Nano specifications](https://doc.cuav.net/en/controller/v5-nano/v5-nano.html)

**Navigation puck.** The circular unit and its manual suggest a CUAV NEO V2 GNSS receiver and compass. Seat the 60 mm diameter, 16 mm tall puck centrally on the Level 4 monocoque crown (`[0, 0, 96] mm`, provisional) with its head mark pointing toward the nose (−Y). [CUAV NEO V2 specifications and dimensional drawing](https://doc.cuav.net/en/gnss/neo-series/neo-v2.html)

**Battery.** A **Tattu 4S (14.8 V nominal) 1800 mAh 75C** LiPo pack measuring **`106 × 36 × 25 mm`** with a mass of **202.0 g** and an XT60 connector. Sling it fore-aft underneath the continuous flat hexagonal undercarriage (`[0, 0, 6] mm`, provisional, `6 mm` ground clearance), where its `106 mm` length sits completely inside the `~114 mm` across-flats hexagonal footprint, retained by twin Velcro straps wrapping through the belly floor. Note: the EMAX RS1606-3300KV motors are rated for 3S–4S LiPo, whereas both the Walksnail Ascent Lite VTX (`3–12.6 V` input) and Radxa ROCK 5C (`5 V` input) require regulated BEC supplies rather than raw 4S battery voltage.

**Optical flow & LiDAR sensor.** A downward-facing **MicoAir MTF-01P** 2-in-1 optical flow (PMW3901, 42° FOV, > 8 cm min distance) and 12 m laser ToF LiDAR rangefinder (808 nm, 1.5° FOV, 0.02–12 m indoor / 8 m bright sun, 100 Hz UART with native `Mavlink_px4` support). Dimensions are `33.2 × 20.8 × 16.8 mm` with `24.3 × 12 mm` (`Ø2.5 mm`) mounting holes and a mass of `8.0 g`. Seat it downward-facing flush with the continuous flat `Z = 32 mm` hexagonal undercarriage on `−X` beside the underslung battery (`[−38.5, 0, 32] mm`, rotated 90° along Y, provisional) so the entire `42°` optical flow cone clears the battery flank by `~9 mm`. [MicoAir MTF-01P product page](https://www.unmannedtechshop.co.uk/products/mtf-01p-2-in-1-optical-flow-12m-lidar-range-sensor-stop-crashing-into-the-floor)

**RC receiver.** A **FrSky R-XSR** 2.4 GHz micro receiver (16-channel SBUS / 8-channel CPPM, Smart Port / F.Port telemetry, `16 × 11 × 5.4 mm`, `1.5 g`) with dual IPEX MHF3 diversity whip antennas. Seat it on the rear Level 1 deck (`[0, +35, 35] mm`, provisional), routing the two diversity antennas in a 90° V out through the rear (`+Y`) arched opening clear of the propellers.

**Digital FPV system.** A **Caddx Walksnail Ascent Lite Kit** (`WN13-4S09B`, 5.730–5.815 GHz digital FPV, 1080p@60 / 720p@100, 147° FOV 1/2.8″ sensor, 3–12.6 V regulated input required on 4S, 4-pin JST 1.0 UART/power, IPEX-1 antenna). Mount the `14 × 12 × 15 mm` micro camera forward-facing (`−Y`) between the twin monocoque nose cheeks on the flat front hex face (`[0, −57, 41] mm`, provisional, lens front at `Y = −72 mm`, with `55 mm` radial clearance from the front propeller arcs; at 147° diagonal FOV, outer front propeller tips may clip the far upper corners). Mount the `30.5 × 30.5 × 3.5 mm` VTX board (`25 × 25 mm` mounting holes, `6.0 g` excluding antenna) centrally on the Level 1 belly deck (`[0, 0, 35] mm`, provisional) directly behind the camera coax, routing its 5.8 GHz IPEX-1 linear dipole antenna past the rear R-XSR, beneath Level 2, and out the rear (`+Y`) arched opening to `[0, +75, 69.5] mm` (`51 mm` clear of the rear propeller discs). The kit’s ~9.5 g mass (excluding mounting hardware) is split provisionally into `7.0 g` for the VTX board + antenna and `2.5 g` for the micro camera.

**Companion computer.** A **Radxa ROCK 5C** single-board computer (Rockchip RK3588S2 SoC, Raspberry Pi-compatible `85.0 × 56.0 mm` PCB with `4 × Ø2.7 mm` mounting holes at `58.0 × 49.0 mm` spacing, Gigabit RJ45, 2× USB 3.0 + 2× USB 2.0 Type-A, full-size HDMI 2.1, USB-C power, 40-pin GPIO, MIPI CSI/DSI & PCIe FPC headers). Seat it centrally on the Level 2 deck (`[0, 0, 52] mm`, provisional) oriented fore-aft so the stacked RJ45/USB-A bank (`~17.1 mm` overall board height) faces the flat rear (`+Y`) arched opening while USB-C, HDMI and GPIO face the side openings, leaving ~15 mm open headroom above the SoC for cooling or a future low-profile heatsink. Because Radxa does not publish an official bare-PCB mass, `48.0 g` is used as a provisional bare-board estimate (excluding heatsink/fan and storage media). [Radxa ROCK 5C documentation](https://docs.radxa.com/)

The two CUAV identifications still need confirmation from the physical labels.

## Mass and centre of gravity

The centre of gravity is a fixed property of the assembled aircraft (independent of propeller rotation), computed at export time from the modelled component centroids and the CAD volume of the 3D-printed airframe. Weight is evaluated in standard downward gravity (`g = 9.81 m/s²`, along `−Z`).

### 3D-printed airframe material (provisional)

Retain **carbon-fibre reinforced PETG (PETG-CF)** as a placeholder material estimate until James finalises materials and wall/infill parameters: neat PETG-CF density **1.29 g/cm³** at **50%** effective fill, giving an effective bulk density of **0.645 g/cm³** across the ~210.0 cm³ modelled monocoque volume (~135.5 g).

### Component masses

| Component | Qty | Unit mass (g) | Total mass (g) | Basis |
| --- | ---: | ---: | ---: | --- |
| 3D-printed monocoque airframe | 1 | ~135.5 | ~135.5 | Provisional: computed from CAD volume (~210.0 cm³) at 0.645 g/cm³ (PETG-CF, 50% fill) |
| Motors (EMAX RS1606-3300KV) | 6 | 15.8 | 94.8 | EMAX specification, excluding wires ([motor inventory](../../docs/hardware/motors.md)) |
| Propellers (101.6 mm / 4 in 2-blade) | 6 | 2.0 | 12.0 | Provisional estimate for 4-inch polycarbonate propellers with M5 nut |
| Flight controller (CUAV V5 Nano) | 1 | 50.0 | 50.0 | [CUAV V5 Nano specification](https://doc.cuav.net/en/controller/v5-nano/v5-nano.html) |
| Navigation puck (CUAV NEO V2) | 1 | 33.0 | 33.0 | [CUAV NEO V2 specification](https://doc.cuav.net/en/gnss/neo-series/neo-v2.html) |
| Battery pack (Tattu 4S 1800 mAh 75C) | 1 | 202.0 | 202.0 | Tattu 4S 1800 mAh 75C specification (`106 × 36 × 25 mm` underslung pack) |
| Optical flow & LiDAR (MicoAir MTF-01P) | 1 | 8.0 | 8.0 | MicoAir specification (flush `−X` aperture in flat hexagonal undercarriage) |
| RC receiver (FrSky R-XSR) | 1 | 1.5 | 1.5 | FrSky specification (rear Level 1 bay, dual V-diversity antennas) |
| Digital VTX & antenna (Walksnail Ascent Lite) | 1 | 7.0 | 7.0 | Caddx VTX board (6.0 g) + provisional 5.8 GHz IPEX-1 antenna (~1.0 g) on Level 1 |
| FPV camera (Walksnail Ascent Lite) | 1 | 2.5 | 2.5 | Provisional share of ~9.5 g Walksnail Ascent Lite Kit (`14 × 12 × 15 mm` nose camera) |
| Companion computer (Radxa ROCK 5C) | 1 | 48.0 | 48.0 | Provisional bare-board estimate for `85 × 56 mm` RK3588S2 SBC on Level 2 (excluding heatsink) |

ESCs, power distribution, regulated BECs for the ROCK 5C (5 V) and Walksnail VTX (≤ 12.6 V), wiring harness, heatsink, and fasteners are not yet modelled and are omitted from this subtotal (~594.3 g, ~5.83 N). Slinging the 202 g Tattu 4S battery directly beneath the continuous flat hexagonal undercarriage keeps the assembled centre of gravity low and within 1.3 mm of the XY origin (`[−0.5, +1.3, 44.7] mm`).
