# Hexacopter

Use millimetres with +Z up. Centre the body at the XY origin and point the nose along −Y, between two arms. Keep the airframe fixed in the CAD assembly while the six rotors turn independently.

This CAD model is a simplified digital representation of the first physical build, serving primarily as a **component packaging and space-requirements reference** for James’s mechanical airframe design (and for visualisation and physics simulation). Companion compute (Radxa ROCK 5C) and its 5 V UPS are removed for this first build; exact structural geometry, shell thickness, materials and reinforcement remain James’s domain.

## Geometry

- Retain the symmetrical six-rotor hexacopter layout with fixed vertical rotor axes at 60° intervals, starting at +X.
- Use 4-inch (**101.6 mm** diameter, **50.8 mm** radius) two-blade propellers, aligned with each arm at rest.
- Space adjacent rotor centres at **1.59 × propeller diameter** (**161.544 mm**). On a regular hexagon this equals the motor circle radius, giving **323.088 mm** (~323 mm) between opposing motor centres and ~59.9 mm clearance between adjacent blade tips.
- Overall aircraft span across opposing outer propeller tips is **424.688 mm** (~425 mm) along X.
- Each arm terminates in a provisional 22 mm motor mount pad (just enclosing the 20.8 mm motor bell and 12 × 12 mm M2 bolt pattern), giving a chassis span excluding propellers of ~345 mm along X (~302 mm along Y; James’s target chassis span is ~330 mm excluding propellers).

## Airframe & central hub packaging (internal-battery reference)

- Retain the lightweight, single-piece reference shell integrating the central hub and six arms with a **regular-hexagon hub base** (`66 mm` circumradius, `~114.3 mm` outer across flats, `132 mm` across opposing vertices; `~104 mm` inner across flats / `~120 mm` inner vertex-to-vertex), aligned with vertices along the arms.
- Form the **undercarriage** as **one continuous, unbroken flat piece** on **`Z = 18 mm`** (`18 mm` ground clearance protecting the downward-facing MTF-01P lenses; `3 mm` thick baseplate, internal hub floor at **`Z = 21 mm`**) spanning the regular-hexagon hub base and the flat undersides of all six arms out to the six motor pods.
- **Two-zone internal-battery central hub (`60.0 mm` total clear internal height, `Z = 21.0..81.0 mm`; external GNSS crown at `Z = 84.5 mm`, overall height `100.5 mm`):**
  - **Lower dedicated internal battery enclosure (`27.0 mm` clear internal height, `Z = 21.0..48.0 mm`):** a dedicated fore-aft protective bay (`39.0 mm` clear width between twin `2.0 mm` side walls, `43.0 mm` outer width, `~111 mm` clear length from the integrated `~3.6–4.3 mm` solid front crash-stop wall at `Y = −54 mm` to the open `39 × 27 mm` rear `+Y` slide-in mouth at `Y = +57 mm`) isolating the **Tattu 4S 1800 mAh 75C (202 g)** pack (`106 × 36 × 25 mm`) from all flight electronics and allowing quick rear battery swaps without disturbing upper wiring:
    - `1.0 mm` anti-slip floor liner pad (`Z = 21.0..22.0 mm`, `34 × 88 mm`, clear of the folded end cuffs),
    - `25.0 mm` LiPo pack (`[0, 0, 22.0] mm`, `Z = 22.0..47.0 mm`, `1.5 mm` side play / `1.0 mm` front play),
    - `1.0 mm` top insertion clearance (`Z = 47.0..48.0 mm`),
    - Paired lateral through-pillar slots (`2.7 × 12.0 mm`, `Z = 35.2..47.2 mm`, `Y = +52.8..+55.5 mm`, cleanly above the `Z ≤ 33.5 mm` rear arm roots) pierce both laterally adjacent rear corner pillars and enclosure side walls so a standard `10 mm` Velcro cable tie (`Z = 36.2..46.2 mm`) feeds through both pillars flush against the battery tail (`Y = +53.0 mm`) and cinches across the rear mouth,
    - Rear 12 AWG power leads exit cleanly below the Velcro strap to a keyed XT60 plug (`[0, +63.5, 24..34] mm`), keeping both the strap and the connector unobstructed for quick field swaps.
    - Four angled lower side vents (`Z = 25..44 mm`) provide battery airflow and visual inspection while keeping the `−X` corner pillar solid around the optical-flow clamp.
  - **Protective enclosure roof / upper electronics floor (`2.0 mm` thickness, `Z = 48.0..50.0 mm`):** continuous separator deck roofing the entire battery enclosure out to `Y = +57 mm` and supporting the upper electronics bay, with dedicated `−X` (`[−36, −20] mm`, MTF-01P SH1.0 UART cable) and `+X` (`[+34, +3] mm`, ESC/auxiliary harness) cable pass-through slots cleanly outside the battery enclosure side walls (`X = ±21.5 mm`).
  - **Upper single-level electronics bay (`31.0 mm` clear internal height, `Z = 50.0..81.0 mm`):** wide arched flat-face openings (`Z = 50..76 mm`) on all six faces give airflow, USB/SD access, ESC routing and antenna exits:
    - **Forward-centre FC zone (`CUAV V5 Nano`, rotated `+90°` CCW in yaw):** `2.0 mm` anti-vibration foam pad directly atop the `Z = 50 mm` separator deck (`Z = 50.0..52.0 mm`) + `14.0 mm` CUAV V5 Nano (`[+4, −20, 52.0] mm`, `Z = 52.0..66.0 mm`, `AHRS_ORIENTATION = Yaw90` / `SENS_BOARD_ROT = ROTATION_YAW_90`) + **`15.0 mm` overhead above the 14 mm PWM shroud (`18.0 mm` above the 11 mm JST-GH deck)** for mated JST-GH connectors, 3-pin ESC PWM plugs and silicone wire bend radius below the `Z = 81.0 mm` ceiling. Rotating `+90°` CCW aims the Micro-USB port and microSD slot straight out the open front (`−Y`) window below the nose camera (`12.5 mm` open front access slot beneath the camera).
    - **Rear power & FPV stack (`Matek PDB-HEX` + `Walksnail Ascent Lite VTX`):** four shared `30.5 × 30.5 mm` M3 standoffs rising from the `Z = 50 mm` electronics floor carry the `49 × 40 × 6 mm` **Matek PDB-HEX** at `[0, +22, 52.5] mm` (`2.5 mm` bottom solder clearance, `Z = 52.5..58.5 mm`), a **`6.0 mm` clear ESC/XT60 wire gap** (`10.4 mm` above PDB PCB top), and a slim `1.5 mm` open-centre VTX adapter plate (`Z = 63.0..64.5 mm`) carrying the `30.5 × 30.5 × 3.5 mm` **Walksnail Ascent Lite VTX** at `[0, +22, 64.5] mm` (`Z = 64.5..68.0 mm`), leaving **`13.0 mm` open thermal/airflow and coax headroom** below the `Z = 81.0 mm` ceiling.
    - **Side & rear upper peripherals:** dedicated micro **9 V / 3 A VTX BEC** (`12 × 16 × 4.5 mm`) on the `+X` electronics deck beside the PDB (`[+32.5, +22, 50.0] mm`) and **FrSky R-XSR** receiver at the rear (`[0, +50.5, 50.0] mm`) resting on the extended battery-enclosure roof with its 90° V-diversity whips exiting `+Y` cleanly above the rear battery mouth.
    - **Lower `−X` optical-flow bay:** downward-facing **MicoAir MTF-01P** seated flush in the continuous flat `Z = 18 mm` hexagonal undercarriage on `−X` (`[−38.5, 0, 18.0] mm`, rotated 90° along Y, `Z = 18.0..34.8 mm`, `6.6 mm` laterally clear of the battery enclosure outer wall at `X = −21.5 mm`, secured by a slim cantilevered `−X` clamp tab at `Z = 34.6..37.0 mm` with `11.0 mm` vertical clearance below the `Z = 48 mm` separator deck and 360° unobstructed downward FOV).
  - **External GNSS crown (`Z = 84.5 mm` top):** `3.5 mm` upper crown roof supporting the circular `Ø60 × 16 mm` **CUAV NEO V2** puck centrally at `[0, 0, 84.5] mm` (`Z = 84.5..100.5 mm`) with unobstructed sky view and clean separation from the PDB and VTX.
  - **Arm-mounted ESC assumption:** individual slim ESCs (6×) are assumed to mount along the six arms rather than inside the central hub, fed from the six peripheral ESC pad pairs on the central PDB-HEX.
- Form twin sculpted nose cheeks emerging from the upper flat front (`−Y`) hexagonal face around the arched opening to cradle the forward-facing Walksnail Ascent Lite micro FPV camera (`[0, −57, 68.5] mm`, provisional — `26.5 mm` above the `Z = 42 mm` rotor plane and clear of both the front battery stop below and FC USB/SD access directly underneath).
- Blend six short integrated landing legs smoothly downward from the flat arm undersides just outside the hexagon vertices (`r = 68 mm`) to flat pads on **Z = 0 mm** (`r = 78 mm`, provisional), keeping the central hexagonal underside unbroken with `18 mm` ground clearance for the downward MTF-01P.
- Seat each motor directly atop the `6 mm` motor pod above the flat `Z = 18 mm` undercarriage (**Z = 24 mm**, provisional) and seat the propeller at **Z = 42 mm** (above the 17 mm bell, placing the propeller disc right at the aircraft CG plane `Z = 42.5 mm`).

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

**Flight controller.** The box photos and manual suggest a CUAV V5 Nano (`60 × 40 × 14 mm`, `50.0 g`). Seat it forward-centre in the upper electronics bay (`[+4, −20, 52.0] mm`, provisional) rotated **`+90°` CCW in yaw** (`AHRS_ORIENTATION = Yaw90` / `SENS_BOARD_ROT = ROTATION_YAW_90`) on a `2.0 mm` anti-vibration foam pad directly atop the `Z = 50 mm` battery-enclosure roof, orienting its Micro-USB port and microSD card slot straight toward the front (`−Y`) arched opening while preserving `15.0 mm` overhead above the rear PWM shroud (`18.0 mm` above the JST-GH deck) for top-entry connectors and wiring. [CUAV V5 Nano specifications](https://doc.cuav.net/en/controller/v5-nano/v5-nano.html)

**Navigation puck.** The circular unit and its manual suggest a CUAV NEO V2 GNSS receiver and compass. Seat the `60 mm` diameter, `16 mm` tall puck centrally on the `Z = 84.5 mm` hub crown (`[0, 0, 84.5] mm`, provisional) with its head mark pointing toward the nose (`−Y`). [CUAV NEO V2 specifications and dimensional drawing](https://doc.cuav.net/en/gnss/neo-series/neo-v2.html)

**Battery.** A **Tattu 4S (14.8 V nominal) 1800 mAh 75C** LiPo pack measuring **`106 × 36 × 25 mm`** with a mass of **202.0 g** and an XT60 connector. House it internally inside its dedicated lower central-hub enclosure (`[0, 0, 22.0] mm`, provisional, resting on a `1.0 mm` anti-slip floor pad inside a `39 × 27 mm` rear-loading protective tunnel walled off from the electronics bay by `2.0 mm` side walls, a `~3.6–4.3 mm` front crash-stop wall, and a `2.0 mm` upper separator roof), retained by a `10 mm` Velcro cable tie threaded laterally through paired `2.7 × 12.0 mm` slots in the two adjacent rear corner pillars (`Z = 36.2..46.2 mm`, above the rear arm roots), with its 12 AWG leads and keyed XT60 plug exiting cleanly beneath the strap (`[0, +63.5, 24..34] mm`) for field disconnect.

**Power distribution & regulation.** Representative first-build central power electronics (assuming six individual arm-mounted ESCs):
- **Matek PDB-HEX** (`49.0 × 40.0 × 6.0 mm`, `12.0 g`, `30.5 × 30.5 mm` & `20 × 20 mm` M3 mounting) seated at `[0, +22, 52.5] mm` on `2.5 mm` M3 standoffs above the `Z = 50 mm` electronics floor, providing six ESC power pad pairs (140 A cont. / 264 A burst), an integrated 264 A current/voltage sensor, and a regulated **5 V / 5 A BEC** supplying the CUAV V5 Nano (and its 5 V peripherals: NEO V2, MTF-01P, R-XSR).
- **Micro 9 V / 3 A VTX BEC** (`12.0 × 16.0 × 4.5 mm`, `2.0 g`, provisional representative step-down module) seated on the `+X` electronics deck beside the PDB (`[+32.5, +22, 50.0] mm`), providing an isolated regulated 9 V rail for the Walksnail Ascent Lite VTX (`3–12.6 V` input limit on 4S).

**Optical flow & LiDAR sensor.** A downward-facing **MicoAir MTF-01P** 2-in-1 optical flow (PMW3901, 42° FOV, > 8 cm min distance) and 12 m laser ToF LiDAR rangefinder (808 nm, 1.5° FOV, 0.02–12 m indoor / 8 m bright sun, 100 Hz UART with native `Mavlink_px4` support). Dimensions are `33.2 × 20.8 × 16.8 mm` with `24.3 × 12 mm` (`Ø2.5 mm`) mounting holes and a mass of `8.0 g`. Seat it downward-facing flush with the continuous flat `Z = 18 mm` hexagonal undercarriage on `−X` beside the internal battery enclosure (`[−38.5, 0, 18.0] mm`, rotated 90° along Y, provisional), giving an unbroken 360° downward FOV (`18 mm` ground clearance) and `6.6 mm` lateral clearance to the battery wall. [MicoAir MTF-01P product page](https://www.unmannedtechshop.co.uk/products/mtf-01p-2-in-1-optical-flow-12m-lidar-range-sensor-stop-crashing-into-the-floor)

**RC receiver.** A **FrSky R-XSR** 2.4 GHz micro receiver (16-channel SBUS / 8-channel CPPM, Smart Port / F.Port telemetry, `16 × 11 × 5.4 mm`, `1.5 g`) with dual IPEX MHF3 diversity whip antennas. Seat it on the rear upper electronics deck (`[0, +50.5, 50.0] mm`, provisional) directly atop the extended battery-enclosure roof, routing the two diversity antennas in a 90° V out through the rear (`+Y`) arched opening clear of both the propellers and the rear battery mouth below.

**Digital FPV system.** A **Caddx Walksnail Ascent Lite Kit** (`WN13-4S09B`, 5.730–5.815 GHz digital FPV, 1080p@60 / 720p@100, 147° FOV 1/2.8″ sensor, 3–12.6 V regulated input supplied by the 9 V BEC, 4-pin JST 1.0 UART/power, IPEX-1 antenna). Mount the `14 × 12 × 15 mm` micro camera forward-facing (`−Y`) between the twin nose cheeks on the upper flat front hex face (`[0, −57, 68.5] mm`, provisional, lens front at `Y = −72 mm`, `26.5 mm` above the `Z = 42 mm` rotor plane). Mount the `30.5 × 30.5 × 3.5 mm` VTX board (`25 × 25 mm` mounting holes, `6.0 g` excluding antenna) above the PDB-HEX on the shared `30.5 × 30.5 mm` rear stack (`[0, +22, 64.5] mm`, provisional, `6.0 mm` clear above PDB components and `13.0 mm` below the hub ceiling), routing its 5.8 GHz IPEX-1 linear dipole antenna straight out the rear (`+Y`) arched opening to `[0, +75, 85.0] mm` (clear of the rear propeller discs). The kit’s ~9.5 g mass (excluding mounting hardware) is split provisionally into `7.0 g` for the VTX board + antenna and `2.5 g` for the micro camera.

The two CUAV identifications still need confirmation from the physical labels.

## Mass and centre of gravity

The centre of gravity is a fixed property of the assembled aircraft (independent of propeller rotation), computed at export time from the modelled component centroids and the CAD volume of the 3D-printed airframe. Weight is evaluated in standard downward gravity (`g = 9.81 m/s²`, along `−Z`).

### 3D-printed airframe material (provisional)

Retain **carbon-fibre reinforced PETG (PETG-CF)** as a placeholder material estimate until James finalises materials and wall/infill parameters: neat PETG-CF density **1.29 g/cm³** at **50%** effective fill, giving an effective bulk density of **0.645 g/cm³** across the ~266.2 cm³ modelled reference shell volume (~171.7 g).

### Component masses

| Component | Qty | Unit mass (g) | Total mass (g) | Basis |
| --- | ---: | ---: | ---: | --- |
| 3D-printed reference airframe | 1 | ~171.7 | ~171.7 | Provisional: computed from CAD volume (~266.2 cm³) at 0.645 g/cm³ (PETG-CF, 50% fill) |
| Motors (EMAX RS1606-3300KV) | 6 | 15.8 | 94.8 | EMAX specification, excluding wires ([motor inventory](../../docs/hardware/motors.md)) |
| Propellers (101.6 mm / 4 in 2-blade) | 6 | 2.0 | 12.0 | Provisional estimate for 4-inch polycarbonate propellers with M5 nut |
| Flight controller (CUAV V5 Nano) | 1 | 50.0 | 50.0 | [CUAV V5 Nano specification](https://doc.cuav.net/en/controller/v5-nano/v5-nano.html) |
| Navigation puck (CUAV NEO V2) | 1 | 33.0 | 33.0 | [CUAV NEO V2 specification](https://doc.cuav.net/en/gnss/neo-series/neo-v2.html) |
| Battery pack (Tattu 4S 1800 mAh 75C) | 1 | 202.0 | 202.0 | Tattu 4S 1800 mAh 75C specification (`106 × 36 × 25 mm` internal bay pack) |
| Power distribution & 5 V BEC (Matek PDB-HEX) | 1 | 12.0 | 12.0 | Provisional representative 6-ESC PDB (`49 × 40 × 6 mm`, 264 A shunt, 5 V / 5 A BEC) |
| VTX voltage regulator (Micro 9 V / 3 A BEC) | 1 | 2.0 | 2.0 | Provisional compact 9 V step-down BEC (`12 × 16 × 4.5 mm`) for Walksnail VTX on 4S |
| Optical flow & LiDAR (MicoAir MTF-01P) | 1 | 8.0 | 8.0 | MicoAir specification (flush `−X` aperture in flat hexagonal undercarriage) |
| RC receiver (FrSky R-XSR) | 1 | 1.5 | 1.5 | FrSky specification (rear upper electronics deck, dual V-diversity antennas) |
| Digital VTX & antenna (Walksnail Ascent Lite) | 1 | 7.0 | 7.0 | Caddx VTX board (6.0 g) + provisional 5.8 GHz IPEX-1 antenna (~1.0 g) above PDB |
| FPV camera (Walksnail Ascent Lite) | 1 | 2.5 | 2.5 | Provisional share of ~9.5 g Walksnail Ascent Lite Kit (`14 × 12 × 15 mm` nose camera) |

Six arm-mounted ESCs, wiring harness and fasteners are not yet modelled and are omitted from this subtotal (~596.5 g, ~5.85 N). Housing the 202 g Tattu 4S battery inside its lower central-hub enclosure (`60.0 mm` total hub internal height) keeps the assembled centre of gravity within 0.6 mm of the XY origin and virtually coplanar with the `Z = 42.0 mm` propeller disc (`[−0.1, −0.6, 42.5] mm`).
