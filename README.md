# HCS12 Password-Protected Task Controller

An embedded program for the Freescale HCS12 microcontroller, written entirely in assembly. After the user enters a password on DIP switches, a hardware timer interrupt moves the system between tasks that control LEDs, read analog sensors and update an LCD. A push button interrupt can end the program at any time.

![Demo of the project running on the board](demo.gif)

*Freescale project board with an Axiom HCS12 module. Some parts are sped up.*

## What it does

1. **Password:** the LCD shows "Enter Password" and the program waits until the 4 DIP switches match the saved value. An LED then turns on and the LCD shows "CORRECT".
2. **LED shifting (10 seconds):** a lit LED moves along the board's LEDs, and a potentiometer sets the speed.
3. **Light sensing (20 seconds):** an LED turns on in the dark and off in bright light, while the LCD shows the live sensor reading in hexadecimal.
4. **Repeat:** the program alternates between steps 2 and 3.
5. **Shutdown:** pressing the push button scrolls "Program has Ended" across the LCD, then turns everything off.

```mermaid
stateDiagram-v2
    [*] --> Password
    Password --> LED_Shifting: correct password
    LED_Shifting --> Light_Sensing: 20 timer ticks
    Light_Sensing --> LED_Shifting: 40 timer ticks
    LED_Shifting --> Shutdown: button pressed
    Light_Sensing --> Shutdown: button pressed
    Shutdown --> [*]
```

## How it works

- **Timing:** the Modulus Down Counter generates an interrupt every 500 ms. Its interrupt service routine decreases the active task's counter, and the main loop changes task when that counter reaches zero.
- **Push button:** the IRQ service routine only turns off one LED and sets a flag. The main loop checks the flag and starts the shutdown, which keeps the interrupt short.
- **Safe startup:** interrupts stay masked until the correct password is entered.
- **Analog inputs:** both sensors share one analog-to-digital converter, so the program switches channel when it changes task.
- **LCD:** each character is sent over SPI as two 4-bit halves.

## Hardware connections

| Part | Connection |
|---|---|
| DIP switches | PORTB, bits 0-3 |
| Shifting LEDs | PORTB, bits 4-7 |
| Password LED | PA0 (active low) |
| Darkness LED | PA1 (active low) |
| Potentiometer | AN5 |
| Photoresistor | AN0 |
| LCD | SPI |
| Push button (PB1) | IRQ interrupt |

## Settings

These values are near the top of `main.asm`, except the darkness threshold, which is in `READ_PHOTO`.

| Setting | Value |
|---|---|
| Password (`PWD_Q3`) | 13 (binary 1101) |
| LED shifting time | 20 ticks |
| Light sensing time | 40 ticks |
| Darkness threshold | 160 out of 255 |

## Build and run

1. Create an HCS12 absolute assembly project in CodeWarrior for your microcontroller, which provides `derivative.inc`.
2. Replace the project's `main.asm` with the one from this repository.
3. Connect the hardware as shown above, then build and load the program onto the board.

## Possible improvements

- Shorten the LCD delay so the text updates and scrolls faster
- Use two light thresholds, so the LED does not flicker near the limit
- Store the password and messages in flash instead of RAM

## About this project
I built this with my teammates as the final project for our Microprocessors Lab (COE324) at the Lebanese American University, Fall 2026. We used Claude as an AI assistant for the code, then wired the circuit and ran the program on the real board.
The biggest thing I took from it is how interrupts let one small processor keep time, read sensors and react to a button without missing anything.
