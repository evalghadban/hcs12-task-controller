; COE324 final project - HCS12

            XDEF Entry, _Startup
            ABSENTRY Entry
            INCLUDE 'derivative.inc'

ROMStart    EQU $4000

; --- Variables and messages ---
            ORG RAMStart
Data        DS.B 1                ; SPI dummy read
SIZE        DS.B 1                ; number of characters left to print
MSG_T5      DC.B "Enter"          ; first LCD line
MESSAGE2    DC.B "Password"       ; second LCD line
PWD_Q3      DC.B 13               ; saved password
COUNTER20   DC.B 20               ; 10 seconds for Task 1
COUNTER40   DC.B 40               ; 20 seconds for Tasks 2 and 3
LEDCOUNT    DC.B 4                ; number of LED positions
ADC_VALUE   DC.B 0                ; last photoresistor reading
INDEX       DC.B 0                ; position in message table
SHIFT       DC.B 0                ; current scroll position
MAXSIZE     DC.B 8                ; LCD line has 8 characters
FRAMES      DC.B 25               ; scroll across the complete message
FLAG        DC.B 0                ; set when PB1 is pressed

; --- Main setup ---
            ORG ROMStart
Entry:
_Startup:
            LDS #RAMEnd+1         ; initialize the stack
            SEI                   ; keep interrupts off here

            ; Set up the ports and peripherals before using the LCD.
mainLoop:
            MOVB #$12,PUCR        ; enable internal pull-ups
            MOVB #$F0,DDRB        ; upper 4 bits for LEDs, lower 4 for DIP switches
            MOVB #$F0,PORTB       ; switch off PORTB LEDs
            MOVB #$03,DDRA        ; PA0 and PA1 are outputs
            MOVB #$FF,PORTA       ; turn off both external LEDs

            ; Set up the PB1 interrupt input
            MOVB #$FE,DDRP        ; PB1 board configuration
            MOVB #$80,INTCR       ; configure IRQ, still disabled

            ; ADC configuration
            MOVB #$C0,ATD0CTL2    ; enable ADC
            MOVB #$08,ATD0CTL3    ; one conversion per sequence
            MOVB #$80,ATD0CTL4    ; 8-bit ADC setting
            MOVB #$A5,ATD0CTL5    ; select AN5 for the potentiometer

            ; SPI connection to the LCD
            MOVB #$52,SPI0CR1     ; SPI settings for LCD
            MOVB #$10,SPI0CR2     ; SPI settings
            MOVB #$38,DDRM        ; SPI pin directions
            MOVB #$00,SPI0BR      ; SPI baud rate
            MOVB #$10,MODRR       ; route SPI signals

            JSR DELAY

            ; Initialize the LCD in 4-bit mode
            LDAA #%00110011
            JSR SENDINST
            LDAA #%00110010
            JSR SENDINST
            LDAA #%00101000
            JSR SENDINST
            LDAA #%00001000
            JSR SENDINST
            LDAA #%00000001
            JSR SENDINST
            LDAA #%00000110
            JSR SENDINST
            LDAA #%00001100
            JSR SENDINST

            ; Print Enter on the first line
            LDX #MSG_T5           ; point X to the first message
            MOVB #5,SIZE          ; print 5 letters
            ; Send one character at a time from the table.
PRINT:
            LDAA 0,X              ; get the current character
            JSR SENDDATA
            INX
            DEC SIZE
            BNE PRINT

            ; Move to line 2 and print Password
            LDAA #%11000000
            JSR SENDINST
            LDX #MESSAGE2
            MOVB #8,SIZE          ; print 8 letters
            ; Same idea for the second LCD line.
PRINT2:
            LDAA 0,X              ; get the current character
            JSR SENDDATA
            INX
            DEC SIZE
            BNE PRINT2

; --- Password check ---
            ; Keep checking the DIP switches until the password matches.
RETESTPASS:
            LDAA PORTB
            COMA
            ANDA #$0F             ; keep only four bits
            CMPA PWD_Q3           ; compare with 13
            BEQ CORRECT
            BRA RETESTPASS

            ; Password accepted: light PA0 and display CORRECT.
CORRECT:
            MOVB #$FE,PORTA       ; PA0 on, PA1 off
            LDAA #$01
            JSR SENDINST
            LDAA #'C'
            JSR SENDDATA
            LDAA #'O'
            JSR SENDDATA
            LDAA #'R'
            JSR SENDDATA
            LDAA #'R'
            JSR SENDDATA
            LDAA #'E'
            JSR SENDDATA
            LDAA #'C'
            JSR SENDDATA
            LDAA #'T'
            JSR SENDDATA
            BRA STARTTASK1

; --- Timer and Task 1 ---
            ; Start the 500 ms timer and initialize both task counters.
STARTTASK1:
            MOVB #20,COUNTER20
            MOVB #40,COUNTER40
            MOVB #4,LEDCOUNT
            MOVB #0,FLAG
            MOVB #$7F,PORTB

            MOVB #$00,MCCTL       ; stop modulus counter
            MOVB #$C7,MCCTL       ; set up the modulus counter
            MOVW #62500,MCCNT     ; reload value for the 500 ms tick
            MOVB #$CF,MCCTL       ; start timer and enable its interrupt
            MOVB #$80,MCFLG       ; clear timer interrupt flag

            MOVB #$C0,INTCR       ; allow PB1 IRQ
            CLI

            ; Stay here for 20 timer interrupts (10 seconds).
TASK1:
            TST FLAG
            BEQ CONTINUE1
            JMP TASK4
CONTINUE1:
            LDAA COUNTER20
            CMPA #0
            BEQ TASK1_DONE

            BRCLR ATD0STAT0,#$80,*
            LDAA ATD0DR0L         ; read ADC value
            JSR DELAY2            ; delay depends on the potentiometer

            TST FLAG
            BEQ CONTINUE2
            JMP TASK4
CONTINUE2:
            LDAA COUNTER20
            CMPA #0
            BEQ TASK1_DONE

            DEC LEDCOUNT
            BEQ RESET_LEDS
            LDAB PORTB
            SEC                   ; put 1 in carry before rotating
            RORB                  ; shift the lit LED to the right
            STAB PORTB
            BRA TASK1

            ; Restart the LED pattern after the fourth position.
RESET_LEDS:
            MOVB #$7F,PORTB
            MOVB #4,LEDCOUNT
            BRA TASK1

; --- Tasks 2 and 3: photoresistor ---
            ; Photoresistor LED on PA1, ADC shown in HEX
            ; Prepare for the photoresistor part.
TASK1_DONE:
            MOVB #$F0,PORTB       ; switch off PORTB LEDs
            MOVB #$FE,PORTA       ; PA0 on, PA1 off
            LDAA #$01             ; Remove previous LCD text once
            JSR SENDINST

            ; Run the light detection and LCD update for 40 interrupts.
TASK2:
            TST FLAG
            BEQ CONTINUE3
            JMP TASK4
CONTINUE3:
            LDAA COUNTER40
            CMPA #0
            BNE READ_PHOTO
            JMP RESTART

            ; Take a fresh reading from the photoresistor.
READ_PHOTO:
            ; Switch to the photoresistor channel
            ; Use the same ADC format
            MOVB #$80,ATD0CTL5    ; switch ADC to AN0 (photoresistor)
WAIT_ADC:
            BRCLR ATD0STAT0,#$80,WAIT_ADC
            LDAA ATD0DR0L         ; read ADC value
            STAA ADC_VALUE        ; save the reading for the LCD

            CMPA #160             ; our darkness threshold is 160
            BHI LEDON
            MOVB #$FE,PORTA       ; PA0 on, PA1 off
            BRA DISPLAY_ADC

            ; Dark enough: switch PA1 on.
LEDON:
            MOVB #$FC,PORTA       ; PA0 and PA1 on

            ; Show the ADC reading as two hexadecimal characters.
DISPLAY_ADC:
            TST FLAG
            BEQ DISPLAY_CONT
            JMP TASK4
DISPLAY_CONT:
            ; Write the new reading at the start of line 1
            LDAA #$80             ; start of LCD line 1
            JSR SENDINST

            ; First hex digit (upper 4 bits)
            LDAA ADC_VALUE
            RORA
            RORA
            RORA
            RORA
            ANDA #$0F             ; keep only four bits
            JSR HEXCHAR

            ; Second hex digit (lower 4 bits)
            LDAA ADC_VALUE
            ANDA #$0F             ; keep only four bits
            JSR HEXCHAR

            ; Repeat while Task 2/3 is active
            BRA TASK2

; --- Hex to ASCII ---
            ; Convert one 4-bit value into a printable character.
HEXCHAR:
            CMPA #9
            BHI HEXLETTER
            ADDA #48              ; make ASCII 0-9
            BRA HEXPRINT
HEXLETTER:
            ADDA #55              ; make ASCII A-F
HEXPRINT:
            JSR SENDDATA
            RTS

; --- Reset for the next cycle ---
            ; Reset the counters and go back to the LED shifting task.
RESTART:
            SEI
            MOVB #20,COUNTER20
            MOVB #40,COUNTER40
            MOVB #4,LEDCOUNT
            MOVB #$7F,PORTB
            MOVB #$FE,PORTA       ; PA0 on, PA1 off
            MOVB #$A5,ATD0CTL5    ; return to AN5 for the potentiometer
            CLI
            JMP TASK1

; --- Timer interrupt ---
            ; Each tick decreases the active task counter.
MCISR_K7:
            MOVB #$80,MCFLG       ; clear timer interrupt flag
            LDAA COUNTER20
            CMPA #0
            BEQ COUNT40
            DEC COUNTER20         ; count Task 1 interrupts
            BRA EXIT_ISR
COUNT40:
            LDAA COUNTER40
            CMPA #0
            BEQ EXIT_ISR
            DEC COUNTER40         ; count Tasks 2/3 interrupts
EXIT_ISR:
            RTI

; --- PB1 interrupt ---
            ; PB1 turns off PA0 and sets the flag for Task 4.
IRQISR:

          BSET PORTA,#$01         ; turn off PA0 as soon as PB1 is pressed
          MOVB #1,FLAG            ; tell the main loop to stop
           RTI

; --- Task 4: scrolling message ---
            ; Stop timer/IRQ before starting the scrolling message.
TASK4:
            SEI                   ; Mask interrupts
            MOVB #$80,INTCR       ; disable PB1 interrupt
            MOVB #$00,MCCTL       ; stop modulus counter

            MOVB #0,INDEX         ; begin at the start of the message
            MOVB #0,SHIFT         ; start scrolling from frame 0
            MOVB #8,MAXSIZE       ; show 8 characters per frame
            MOVB #25,FRAMES       ; 25 frames to move the message across

            ; Clear the previous LCD content
            LDAA #$01
            JSR SENDINST

            ; Keep LCD on without cursor
            LDAA #$0C
            JSR SENDINST

            LDY #ENDMSG           ; Y points to the scrolling text

            ; Print an eight-character window on LCD line 2.
START:
            ; Go to the beginning of line 2
            LDAA #%11000000
            JSR SENDINST

CONT:
            LDAB INDEX
            LDAA B,Y              ; read the next character from the table
            JSR SENDDATA
            INC INDEX
            DEC MAXSIZE
            BNE CONT

            MOVB #8,MAXSIZE       ; show 8 characters per frame
            JSR DELAY3            ; pause before moving the text
            INC SHIFT
            MOVB SHIFT,INDEX      ; start the next frame one position later
            DEC FRAMES
            BNE START

; --- Turn everything off ---
            ; Turn off the LEDs and LCD when the message has passed.
DONE:
            SEI
            MOVB #$80,INTCR       ; disable PB1 interrupt
            MOVB #$00,MCCTL       ; stop modulus counter
            MOVB #$F0,PORTB       ; switch off PORTB LEDs
            MOVB #$FF,PORTA       ; turn off both external LEDs
            LDAA #$08             ; turn LCD display off
            JSR SENDINST

            ; Stay here so the program does not restart.
STOP4:
            BRA STOP4

; --- LCD / SPI routines ---
            ; SPI byte transfer used by the LCD routines.
SENDSPI:
            STAA SPI0DR           ; send a byte over SPI
WAIT_SPI:
            BRCLR SPI0SR,#$80,WAIT_SPI
            MOVB SPI0DR,Data      ; read SPI data register
            RTS

            ; Send the command in two 4-bit parts.
SENDINST:
            TAB
            RORA
            RORA
            RORA
            RORA
            ORAA #%10000000
            ANDA #%10001111
            JSR SENDSPI
            ANDA #%00001111
            JSR SENDSPI
            JSR DELAY
            TBA
            ORAA #%10000000
            ANDA #%10001111
            JSR SENDSPI
            ANDA #%00001111
            JSR SENDSPI
            JSR DELAY
            RTS

            ; Send one character to the LCD in two 4-bit parts.
SENDDATA:
            TAB
            RORA
            RORA
            RORA
            RORA
            ORAA #%11100000
            ANDA #%11001111
            JSR SENDSPI
            ANDA #%01001111
            JSR SENDSPI
            JSR DELAY
            TBA
            ORAA #%11100000
            ANDA #%11001111
            JSR SENDSPI
            ANDA #%01001111
            JSR SENDSPI
            JSR DELAY
            RTS

; --- Potentiometer delay ---
            ; Use the upper four ADC bits to set the shifting delay.
DELAY2:
            PSHX
            RORA
            RORA
            RORA
            RORA
            ANDA #$0F             ; keep only four bits
            CMPA #0
            BNE OUTER2
            LDAA #1
OUTER2:
            LDX #3000             ; inner delay loop
AGAIN2:
            PSHB
            PULB
            PSHB
            PULB
            PSHB
            PULB
            DEX
            BNE AGAIN2
            DECA
            BNE OUTER2
            PULX
            RTS

; --- Scrolling delay ---
            ; Software delay for the scrolling animation.
DELAY3:
            PSHX
            LDX #21052            ; delay used between scroll frames
AGAIN3:
            PSHB
            PULB
            PSHB
            PULB
            PSHB
            PULB
            DEX
            BNE AGAIN3
            PULX
            RTS

; --- LCD delay ---
            ; Short delay between LCD writes.
DELAY:
            PSHX
            LDX #4210             ; small LCD timing delay
AGAIN:
            PSHB
            PULB
            PSHB
            PULB
            PSHB
            PULB
            DEX
            BNE AGAIN
            PULX
            RTS

; --- End message ---
            ; 7 spaces before and 8 after the message
            ; 25 different 8-character windows
            ; Extra spaces allow the text to scroll fully off-screen.
ENDMSG:
            DC.B "       Program has Ended        " ; spaces let the message enter and leave the display

; --- Interrupt vectors ---
            ORG $FFCA
            DC.W MCISR_K7         ; modulus counter ISR
            ORG $FFF2
            DC.W IRQISR           ; PB1 IRQ ISR
            ORG $FFFE
            DC.W Entry            ; reset/start address
