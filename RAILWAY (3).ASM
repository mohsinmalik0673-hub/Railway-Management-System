; ==========================================================
;  RAILWAY RESERVATION AND MANAGEMENT SYSTEM  (8086, TASM/MASM)
;  Singly linked lists : trains, tickets
;  Doubly linked list  : route of each train
;  Queue               : waiting list of each train
;  Stack               : cancellation history and undo
; ==========================================================
.MODEL SMALL
.STACK 200h

; train node
TNEXT EQU 0
TNUM  EQU 2
TCAP  EQU 4
TUSED EQU 6
THEAD EQU 8
TTAIL EQU 10
QF    EQU 12
QR    EQU 14
TNAM  EQU 16            ; 16 bytes
TTIM  EQU 32            ; 6 bytes
TSIZE EQU 38
; station node
SNEXT EQU 0
SPREV EQU 2
SKM   EQU 4
SNAM  EQU 6             ; 16 bytes
SSIZE EQU 22
; ticket node
KNEXT EQU 0             ; all-tickets list
KQ    EQU 2             ; waiting queue link
KSTK  EQU 4             ; cancel stack link
KPNR  EQU 6
KTRN  EQU 8             ; train number
KFARE EQU 10
KFEE  EQU 12            ; kept by railway after cancel
KSTAT EQU 14            ; 1 confirmed, 2 waiting, 3 cancelled
KAGE  EQU 16
KCLS  EQU 18
KNAM  EQU 20            ; 16 bytes
KFROM EQU 36            ; 16 bytes
KTO   EQU 52            ; 16 bytes
KSIZE EQU 68

MAXT  EQU 6
MAXS  EQU 40
MAXK  EQU 50

.DATA
tPool  DB MAXT*TSIZE DUP(0)     ; free train slot has TNUM = 0
sPool  DB MAXS*SSIZE DUP(0)     ; free station slot has SNAM = 0
kPool  DB MAXK*KSIZE DUP(0)
kCount DW 0
tList  DW 0                     ; head of train list
kHead  DW 0
kTail  DW 0
top    DW 0                     ; top of cancel stack
nextPnr DW 1001
revLo  DW 0                     ; 32-bit revenue
revHi  DW 0
color  DB 07h
srcBuf DB 16 DUP(0)
dstBuf DB 16 DUP(0)
found  DB 0
newK   DW 0
srcKm  DW 0
dist   DW 0

; line input buffer for INT 21h / 0Ah
inBuf  DB 16, 0, 17 DUP(0)
line   EQU inBuf+2

mTitle DB '======== RAILWAY RESERVATION AND MANAGEMENT SYSTEM ========',0
mMain  DB '1. Passenger Menu',13,10,'2. Admin Menu',13,10,'3. Exit',0
mPass  DB '--- PASSENGER MENU ---',13,10
       DB '1. View trains',13,10,'2. View route (both directions)',13,10
       DB '3. Search trains and fares',13,10,'4. Book ticket',13,10
       DB '5. Cancel ticket',13,10,'6. Check PNR status',13,10
       DB '7. View waiting list',13,10,'0. Back',0
mAdm   DB '--- ADMIN MENU ---',13,10
       DB '1. Add train',13,10,'2. Remove train',13,10,'3. View trains',13,10
       DB '4. Add station to route',13,10,'5. Remove station',13,10
       DB '6. Cancellation history',13,10,'7. Undo last cancellation',13,10
       DB '8. System statistics',13,10,'0. Back',0
pChoice DB 'Choice: ',0
pPass  DB 'Admin password: ',0
secret DB 'admin123',0
pNum   DB 'Train number: ',0
pName  DB 'Name: ',0
pTime  DB 'Departure time (e.g. 08:00): ',0
pCap   DB 'Total seats (1-20): ',0
pStn   DB 'Station name: ',0
pKm    DB 'Distance from start in km (0-2000): ',0
pSrc   DB 'From station: ',0
pDst   DB 'To station: ',0
qAge   DB 'Age (1-120): ',0
pCls   DB 'Class 1=Economy 2=AC Standard 3=AC Business: ',0
pPnr   DB 'PNR: ',0
pKey   DB 'Press any key...',0

sBad   DB 'Invalid input!',0
sNoTr  DB 'Train not found.',0
sNoSt  DB 'Station not found on this route.',0
sDir   DB 'This train does not run in that direction.',0
sDup   DB 'Already exists.',0
sFull  DB 'Storage is full.',0
sBusy  DB 'Cannot remove: train has active tickets.',0
sDone  DB 'Done.',0
sWrong DB 'Wrong password.',0
sNone  DB 'No records.',0
sNoPnr DB 'PNR not found.',0
sAlr   DB 'Ticket is already cancelled.',0
sEcon  DB '  Economy ',0
sStd   DB '  AC-Std ',0
sBus   DB '  AC-Bus ',0
sFree  DB '  Free seats: ',0
sWait  DB '  Waiting: ',0
sUnit    DB ' km',0
sRs    DB 'Rs ',0
sFwd   DB 'Start -> End:',0
sBwd   DB 'End -> Start:',0
sArrow DB ' <-> ',0
sTo    DB ' to ',0
sConf  DB 'CONFIRMED',0
sWtg   DB 'WAITING, queue position ',0
sCan   DB 'CANCELLED',0
sRef   DB 'Cancelled. Refund: Rs ',0
sProm  DB 'Waiting passenger confirmed, PNR ',0
sUndo  DB 'Ticket restored:',0
sTrs   DB 'Trains:            ',0
sCnf   DB 'Confirmed tickets: ',0
sWts   DB 'Waiting tickets:   ',0
sCns   DB 'Cancelled tickets: ',0
sRev   DB 'Revenue:        Rs ',0
sDash  DB ' - ',0
sBye   DB 'Thank you! Allah Hafiz.',0
sArr   DB 'Your train is leaving the station...',0

car1   DB '       ____      ___________   ___________',0
car2   DB ' _____|[]  |_   |[] [] [] []| |[] [] [] []|',0
car3   DB ' |___________|--|___________|-|___________|',0
car4   DB '   O O   O O      O O   O O     O O   O O',0
rail   DB '==============================================================================',0

; sample data
n1     DB 'Green Line',0
h1     DB '08:00',0
n2     DB 'Millat Express',0
h2     DB '19:30',0
c1     DB 'Karachi',0
c2     DB 'Multan',0
c3     DB 'Lahore',0
c4     DB 'Layyah',0

.CODE
; ================= MAIN =================
MAIN PROC
    MOV AX, @DATA
    MOV DS, AX
    MOV ES, AX
    CLD
    CALL SEED
MAIN_LOOP:
    CALL HEADER
    LEA SI, mMain
    CALL PRINTLN
    CALL MENUKEY
    CMP AX, 1
    JNE MAIN_2
    CALL PASSENGER
    JMP MAIN_LOOP
MAIN_2:
    CMP AX, 2
    JNE MAIN_3
    CALL ADMIN
    JMP MAIN_LOOP
MAIN_3:
    CMP AX, 3
    JNE MAIN_LOOP
    LEA SI, sBye
    CALL PRINTLN
    MOV AX, 4C00h
    INT 21h
MAIN ENDP

PASSENGER PROC
PS_LOOP:
    CALL HEADER
    LEA SI, mPass
    CALL PRINTLN
    CALL MENUKEY
    CMP AX, 0
    JNE PS_1
    RET
PS_1:
    CMP AX, 1
    JNE PS_2
    CALL VIEWTRAINS
    JMP PS_WAIT
PS_2:
    CMP AX, 2
    JNE PS_3
    CALL VIEWROUTE
    JMP PS_WAIT
PS_3:
    CMP AX, 3
    JNE PS_4
    CALL SEARCH
    JMP PS_WAIT
PS_4:
    CMP AX, 4
    JNE PS_5
    CALL BOOK
    JMP PS_WAIT
PS_5:
    CMP AX, 5
    JNE PS_6
    CALL CANCEL
    JMP PS_WAIT
PS_6:
    CMP AX, 6
    JNE PS_7
    CALL STATUS
    JMP PS_WAIT
PS_7:
    CMP AX, 7
    JNE PS_LOOP
    CALL WAITLIST
PS_WAIT:
    CALL WAITK
    JMP PS_LOOP
PASSENGER ENDP

ADMIN PROC
    LEA SI, pPass
    CALL ASK
    LEA SI, line
    LEA DI, secret
    CALL SAME
    JE AD_LOOP
    LEA SI, sWrong
    CALL ERROR
    CALL WAITK
    RET
AD_LOOP:
    CALL HEADER
    LEA SI, mAdm
    CALL PRINTLN
    CALL MENUKEY
    CMP AX, 0
    JNE AD_1
    RET
AD_1:
    CMP AX, 1
    JNE AD_2
    CALL ADDTRAIN
    JMP AD_WAIT
AD_2:
    CMP AX, 2
    JNE AD_3
    CALL DELTRAIN
    JMP AD_WAIT
AD_3:
    CMP AX, 3
    JNE AD_4
    CALL VIEWTRAINS
    JMP AD_WAIT
AD_4:
    CMP AX, 4
    JNE AD_5
    CALL ADDSTATION
    JMP AD_WAIT
AD_5:
    CMP AX, 5
    JNE AD_6
    CALL DELSTATION
    JMP AD_WAIT
AD_6:
    CMP AX, 6
    JNE AD_7
    CALL HISTORY
    JMP AD_WAIT
AD_7:
    CMP AX, 7
    JNE AD_8
    CALL UNDO
    JMP AD_WAIT
AD_8:
    CMP AX, 8
    JNE AD_LOOP
    CALL STATS
AD_WAIT:
    CALL WAITK
    JMP AD_LOOP
ADMIN ENDP

; ================= TRAINS (singly linked list) =================
; AX = train number -> BX = node, or 0
FINDTRAIN PROC
    MOV BX, tList
FT_LOOP:
    CMP BX, 0
    JE FT_END
    CMP [BX+TNUM], AX
    JE FT_END
    MOV BX, [BX+TNEXT]
    JMP FT_LOOP
FT_END:
    RET
FINDTRAIN ENDP

; ask a train number -> BX = node, CF=1 if not found
ASKTRAIN PROC
    LEA SI, pNum
    CALL ASKNUM
    JC AT_NO
    CALL FINDTRAIN
    CMP BX, 0
    JE AT_NO
    CLC
    RET
AT_NO:
    LEA SI, sNoTr
    CALL ERROR
    STC
    RET
ASKTRAIN ENDP

; AX = number, CX = seats, SI = name, DX = time -> BX = node, CF=1 if full
NEWTRAIN PROC
    PUSH AX
    MOV BX, OFFSET tPool
    MOV AX, MAXT
NT_FIND:
    CMP WORD PTR [BX+TNUM], 0
    JE NT_GOT
    ADD BX, TSIZE
    DEC AX
    JNZ NT_FIND
    POP AX
    STC
    RET
NT_GOT:
    POP AX
    MOV [BX+TNUM], AX
    MOV [BX+TCAP], CX
    MOV WORD PTR [BX+TUSED], 0
    MOV WORD PTR [BX+THEAD], 0
    MOV WORD PTR [BX+TTAIL], 0
    MOV WORD PTR [BX+QF], 0
    MOV WORD PTR [BX+QR], 0
    MOV WORD PTR [BX+TNEXT], 0
    LEA DI, [BX+TNAM]
    CALL COPY
    MOV SI, DX
    LEA DI, [BX+TTIM]
    CALL COPY
    MOV SI, OFFSET tList       ; SI = address of a "next" field
NT_END:
    CMP WORD PTR [SI], 0
    JE NT_LINK
    MOV SI, [SI]               ; TNEXT is offset 0
    JMP NT_END
NT_LINK:
    MOV [SI], BX
    CLC
    RET
NEWTRAIN ENDP

ADDTRAIN PROC
    LEA SI, pNum
    CALL ASKNUM
    JC ADT_BAD
    CMP AX, 0
    JE ADT_BAD
    CALL FINDTRAIN
    CMP BX, 0
    JNE ADT_DUP
    MOV BX, kHead              ; number must not be used by old tickets
ADT_CHK:
    CMP BX, 0
    JE ADT_OK
    CMP [BX+KTRN], AX
    JE ADT_DUP
    MOV BX, [BX+KNEXT]
    JMP ADT_CHK
ADT_OK:
    PUSH AX
    LEA SI, pCap
    CALL ASKNUM
    JC ADT_BAD1
    CMP AX, 1
    JB ADT_BAD1
    CMP AX, 20
    JA ADT_BAD1
    PUSH AX
    LEA SI, pName
    CALL ASK
    POP CX
    POP AX
    CMP inBuf+1, 0
    JE ADT_BAD
    PUSH AX
    PUSH CX
    LEA DX, h1                 ; default time, replaced below
    LEA SI, line
    CALL NEWTRAIN
    POP CX
    POP AX
    JC ADT_FULL
    LEA SI, pTime
    CALL ASK
    MOV inBuf+7, 0             ; keep 5 characters
    LEA SI, line
    LEA DI, [BX+TTIM]
    CALL COPY
    LEA SI, sDone
    CALL OKMSG
    RET
ADT_BAD1:
    POP AX
ADT_BAD:
    LEA SI, sBad
    CALL ERROR
    RET
ADT_DUP:
    LEA SI, sDup
    CALL ERROR
    RET
ADT_FULL:
    LEA SI, sFull
    CALL ERROR
    RET
ADDTRAIN ENDP

DELTRAIN PROC
    CALL ASKTRAIN
    JC DT_END
    CMP WORD PTR [BX+TUSED], 0
    JNE DT_BUSY
    CMP WORD PTR [BX+QF], 0
    JNE DT_BUSY
DT_FREE:                       ; free all route nodes
    MOV SI, [BX+THEAD]
    CMP SI, 0
    JE DT_UNLINK
    MOV AX, [SI+SNEXT]
    MOV [BX+THEAD], AX
    MOV BYTE PTR [SI+SNAM], 0
    JMP DT_FREE
DT_UNLINK:
    MOV SI, OFFSET tList
DT_FIND:
    CMP [SI], BX
    JE DT_CUT
    MOV SI, [SI]
    JMP DT_FIND
DT_CUT:
    MOV AX, [BX+TNEXT]
    MOV [SI], AX
    MOV WORD PTR [BX+TNUM], 0
    LEA SI, sDone
    CALL OKMSG
DT_END:
    RET
DT_BUSY:
    LEA SI, sBusy
    CALL ERROR
    RET
DELTRAIN ENDP

VIEWTRAINS PROC
    MOV BX, tList
    CMP BX, 0
    JNE VT_LOOP
    LEA SI, sNone
    CALL PRINTLN
    RET
VT_LOOP:
    CMP BX, 0
    JE VT_END
    CALL TRAINLINE
    LEA SI, sFree
    CALL PRINT
    MOV AX, [BX+TCAP]
    SUB AX, [BX+TUSED]
    CALL PRINTNUM
    LEA SI, sWait
    CALL PRINT
    CALL QCOUNT
    CALL PRINTNUM
    CALL NEWLINE
    CALL SEATBAR
    MOV BX, [BX+TNEXT]
    JMP VT_LOOP
VT_END:
    RET
VIEWTRAINS ENDP

; print "number - name - time" of train BX
TRAINLINE PROC
    MOV color, 0Eh
    MOV AX, [BX+TNUM]
    CALL PRINTNUM
    LEA SI, sDash
    CALL PRINT
    LEA SI, [BX+TNAM]
    CALL PRINT
    LEA SI, sDash
    CALL PRINT
    LEA SI, [BX+TTIM]
    CALL PRINT
    MOV color, 0Fh
    RET
TRAINLINE ENDP

; visual seat map: red [X] booked, green [ ] free
SEATBAR PROC
    MOV CX, [BX+TCAP]
    MOV DX, [BX+TUSED]
SB_LOOP:
    MOV color, 0Ah
    MOV AH, ' '
    CMP DX, 0
    JE SB_DRAW
    DEC DX
    MOV color, 0Ch
    MOV AH, 'X'
SB_DRAW:
    MOV AL, '['
    CALL PUTC
    MOV AL, AH
    CALL PUTC
    MOV AL, ']'
    CALL PUTC
    LOOP SB_LOOP
    MOV color, 0Fh
    CALL NEWLINE
    RET
SEATBAR ENDP

; ================= ROUTE (doubly linked list) =================
; BX = train, SI = name, AX = km : sorted insert. CF=1 if pool full
INSSTATION PROC
    PUSH AX
    PUSH SI
    MOV DI, OFFSET sPool
    MOV CX, MAXS
IS_FIND:
    CMP BYTE PTR [DI+SNAM], 0
    JE IS_GOT
    ADD DI, SSIZE
    LOOP IS_FIND
    POP SI
    POP AX
    STC
    RET
IS_GOT:
    MOV DX, DI                 ; DX = new node
    ADD DI, SNAM
    POP SI
    CALL COPY
    POP AX
    MOV DI, DX
    MOV [DI+SKM], AX
    MOV SI, [BX+THEAD]         ; SI = first node with bigger km
IS_WALK:
    CMP SI, 0
    JE IS_PLACE
    CMP [SI+SKM], AX
    JA IS_PLACE
    MOV SI, [SI+SNEXT]
    JMP IS_WALK
IS_PLACE:
    MOV [DI+SNEXT], SI
    CMP SI, 0
    JE IS_ATEND
    MOV AX, [SI+SPREV]
    MOV [SI+SPREV], DI
    JMP IS_PREV
IS_ATEND:
    MOV AX, [BX+TTAIL]
    MOV [BX+TTAIL], DI
IS_PREV:
    MOV [DI+SPREV], AX
    CMP AX, 0
    JE IS_HEAD
    MOV SI, AX
    MOV [SI+SNEXT], DI
    CLC
    RET
IS_HEAD:
    MOV [BX+THEAD], DI
    CLC
    RET
INSSTATION ENDP

; BX = train, typed name in line -> SI = station or 0
FINDSTATION PROC
    MOV SI, [BX+THEAD]
FS_LOOP:
    CMP SI, 0
    JE FS_END
    PUSH SI
    ADD SI, SNAM
    LEA DI, line
    CALL SAME
    POP SI
    JE FS_END
    MOV SI, [SI+SNEXT]
    JMP FS_LOOP
FS_END:
    RET
FINDSTATION ENDP

; print station SI
STNLINE PROC
    PUSH SI
    ADD SI, SNAM
    CALL PRINT
    POP SI
    MOV AL, ' '
    CALL PUTC
    MOV AL, '('
    CALL PUTC
    MOV AX, [SI+SKM]
    CALL PRINTNUM
    PUSH SI
    LEA SI, sUnit
    CALL PRINT
    POP SI
    MOV AL, ')'
    CALL PUTC
    RET
STNLINE ENDP

SHOWROUTE PROC                 ; BX = train
    LEA SI, sFwd
    CALL PRINTLN
    MOV SI, [BX+THEAD]
SR_F:
    CMP SI, 0
    JE SR_B0
    CALL STNLINE
    MOV SI, [SI+SNEXT]
    CMP SI, 0
    JE SR_B0
    PUSH SI
    LEA SI, sArrow
    CALL PRINT
    POP SI
    JMP SR_F
SR_B0:
    CALL NEWLINE
    LEA SI, sBwd
    CALL PRINTLN
    MOV SI, [BX+TTAIL]
SR_R:
    CMP SI, 0
    JE SR_END
    CALL STNLINE
    MOV SI, [SI+SPREV]
    CMP SI, 0
    JE SR_END
    PUSH SI
    LEA SI, sArrow
    CALL PRINT
    POP SI
    JMP SR_R
SR_END:
    CALL NEWLINE
    RET
SHOWROUTE ENDP

VIEWROUTE PROC
    CALL ASKTRAIN
    JC VR_END
    CALL SHOWROUTE
VR_END:
    RET
VIEWROUTE ENDP

ADDSTATION PROC
    CALL ASKTRAIN
    JC ADS_END
    LEA SI, pKm
    CALL ASKNUM
    JC ADS_BAD
    CMP AX, 2000
    JA ADS_BAD
    MOV SI, [BX+THEAD]
ADS_KM:
    CMP SI, 0
    JE ADS_NAME
    CMP [SI+SKM], AX
    JE ADS_DUP
    MOV SI, [SI+SNEXT]
    JMP ADS_KM
ADS_NAME:
    PUSH AX
    LEA SI, pStn
    CALL ASK
    CALL FINDSTATION
    POP AX
    CMP SI, 0
    JNE ADS_DUP
    CMP inBuf+1, 0
    JE ADS_BAD
    LEA SI, line
    CALL INSSTATION
    JC ADS_FULL
    LEA SI, sDone
    CALL OKMSG
ADS_END:
    RET
ADS_BAD:
    LEA SI, sBad
    CALL ERROR
    RET
ADS_DUP:
    LEA SI, sDup
    CALL ERROR
    RET
ADS_FULL:
    LEA SI, sFull
    CALL ERROR
    RET
ADDSTATION ENDP

DELSTATION PROC
    CALL ASKTRAIN
    JC DS_END
    CALL SHOWROUTE
    LEA SI, pStn
    CALL ASK
    CALL FINDSTATION
    CMP SI, 0
    JE DS_NO
    MOV DI, [SI+SPREV]
    MOV AX, [SI+SNEXT]
    CMP DI, 0
    JE DS_HEAD
    MOV [DI+SNEXT], AX
    JMP DS_NEXT
DS_HEAD:
    MOV [BX+THEAD], AX
DS_NEXT:
    CMP AX, 0
    JE DS_TAIL
    XCHG AX, DI                ; AX = prev, DI = next
    MOV [DI+SPREV], AX
    JMP DS_FREE
DS_TAIL:
    MOV [BX+TTAIL], DI
DS_FREE:
    MOV BYTE PTR [SI+SNAM], 0
    LEA SI, sDone
    CALL OKMSG
DS_END:
    RET
DS_NO:
    LEA SI, sNoSt
    CALL ERROR
    RET
DELSTATION ENDP

; ================= SEARCH AND FARE =================
SEARCH PROC
    LEA SI, pSrc
    CALL ASK
    LEA SI, line
    LEA DI, srcBuf
    CALL COPY
    LEA SI, pDst
    CALL ASK
    LEA SI, line
    LEA DI, dstBuf
    CALL COPY
    MOV found, 0
    MOV BX, tList
SE_LOOP:
    CMP BX, 0
    JE SE_END
    LEA SI, srcBuf
    CALL FINDNAMED
    CMP SI, 0
    JE SE_NEXT
    MOV AX, [SI+SKM]
    PUSH AX
    LEA SI, dstBuf
    CALL FINDNAMED
    POP AX
    CMP SI, 0
    JE SE_NEXT
    MOV DX, [SI+SKM]
    SUB DX, AX                 ; DX = distance
    JBE SE_NEXT
    MOV found, 1
    PUSH DX
    CALL TRAINLINE
    LEA SI, sFree
    CALL PRINT
    MOV AX, [BX+TCAP]
    SUB AX, [BX+TUSED]
    CALL PRINTNUM
    CALL NEWLINE
    POP AX                     ; fare = km x class (1, 2, 3)
    PUSH AX
    CALL PRINTNUM
    LEA SI, sUnit
    CALL PRINT
    LEA SI, sEcon
    CALL PRINT
    POP AX
    PUSH AX
    CALL PRINTNUM
    LEA SI, sStd
    CALL PRINT
    POP AX
    PUSH AX
    SHL AX, 1
    CALL PRINTNUM
    LEA SI, sBus
    CALL PRINT
    POP AX
    MOV CX, 3
    MUL CX
    CALL PRINTNUM
    CALL NEWLINE
SE_NEXT:
    MOV BX, [BX+TNEXT]
    JMP SE_LOOP
SE_END:
    CMP found, 0
    JNE SE_RET
    LEA SI, sNone
    CALL ERROR
SE_RET:
    RET
SEARCH ENDP

; BX = train, SI = name -> SI = station or 0
FINDNAMED PROC
    MOV DI, [BX+THEAD]
FN_LOOP:
    CMP DI, 0
    JE FN_END
    PUSH SI
    PUSH DI
    ADD DI, SNAM
    CALL SAME
    POP DI
    POP SI
    JE FN_END
    MOV DI, [DI+SNEXT]
    JMP FN_LOOP
FN_END:
    MOV SI, DI
    RET
FINDNAMED ENDP

; ================= BOOKING =================
BOOK PROC
    CALL VIEWTRAINS
    CALL ASKTRAIN
    JNC BK_1
    RET
BK_1:
    CMP kCount, MAXK
    JB BK_2
    LEA SI, sFull
    CALL ERROR
    RET
BK_2:
    CALL SHOWROUTE
    MOV AX, kCount             ; DI = next free ticket node
    MOV CX, KSIZE
    MUL CX
    MOV DI, OFFSET kPool
    ADD DI, AX
    MOV newK, DI
    LEA SI, pSrc
    CALL ASK
    CALL FINDSTATION
    CMP SI, 0
    JNE BK_S1
    JMP BK_NOST
BK_S1:
    MOV AX, [SI+SKM]
    MOV srcKm, AX
    ADD SI, SNAM
    MOV DI, newK
    ADD DI, KFROM
    CALL COPY
    LEA SI, pDst
    CALL ASK
    CALL FINDSTATION
    CMP SI, 0
    JNE BK_S2
    JMP BK_NOST
BK_S2:
    MOV AX, [SI+SKM]
    ADD SI, SNAM
    MOV DI, newK
    ADD DI, KTO
    CALL COPY
    SUB AX, srcKm
    JA BK_S3
    JMP BK_DIR
BK_S3:
    MOV dist, AX
    LEA SI, pName
    CALL ASK
    CMP inBuf+1, 0
    JNE BK_S4
    JMP BK_BAD
BK_S4:
    LEA SI, line
    MOV DI, newK
    ADD DI, KNAM
    CALL COPY
    LEA SI, qAge
    CALL ASKNUM
    JNC BK_S5
    JMP BK_BAD
BK_S5:
    CMP AX, 1
    JAE BK_S6
    JMP BK_BAD
BK_S6:
    CMP AX, 120
    JBE BK_S7
    JMP BK_BAD
BK_S7:
    MOV DI, newK
    MOV [DI+KAGE], AX
    LEA SI, pCls
    CALL ASKNUM
    JNC BK_S8
    JMP BK_BAD
BK_S8:
    CMP AX, 1
    JAE BK_S9
    JMP BK_BAD
BK_S9:
    CMP AX, 3
    JBE BK_S10
    JMP BK_BAD
BK_S10:
    MOV DI, newK
    MOV [DI+KCLS], AX
    MUL dist                   ; fare = class x km
    MOV [DI+KFARE], AX
    MOV AX, nextPnr
    MOV [DI+KPNR], AX
    INC nextPnr
    MOV AX, [BX+TNUM]
    MOV [DI+KTRN], AX
    MOV WORD PTR [DI+KNEXT], 0
    INC kCount
    CMP kHead, 0               ; add at tail of ticket list, O(1)
    JNE BK_TAIL
    MOV kHead, DI
    JMP BK_SET
BK_TAIL:
    MOV SI, kTail
    MOV [SI+KNEXT], DI
BK_SET:
    MOV kTail, DI
    CALL SEAT_OR_QUEUE
    CALL SHOWTICKET
    CMP WORD PTR [DI+KSTAT], 1
    JNE BK_END
    CALL WAITK
    CALL ANIMATE
BK_END:
    RET
BK_NOST:
    LEA SI, sNoSt
    CALL ERROR
    RET
BK_DIR:
    LEA SI, sDir
    CALL ERROR
    RET
BK_BAD:
    LEA SI, sBad
    CALL ERROR
    RET
BOOK ENDP

; DI = ticket, BX = train : confirm if seat free, else enqueue
SEAT_OR_QUEUE PROC
    MOV AX, [BX+TUSED]
    CMP AX, [BX+TCAP]
    JAE SQ_Q
    CALL CONFIRM
    RET
SQ_Q:
    MOV WORD PTR [DI+KSTAT], 2
    MOV WORD PTR [DI+KQ], 0
    CMP WORD PTR [BX+QF], 0
    JNE SQ_REAR
    MOV [BX+QF], DI
    MOV [BX+QR], DI
    RET
SQ_REAR:
    MOV SI, [BX+QR]
    MOV [SI+KQ], DI
    MOV [BX+QR], DI
    RET
SEAT_OR_QUEUE ENDP

CONFIRM PROC                   ; DI = ticket, BX = train
    MOV WORD PTR [DI+KSTAT], 1
    INC WORD PTR [BX+TUSED]
    MOV AX, [DI+KFARE]
    ADD revLo, AX
    ADC revHi, 0
    RET
CONFIRM ENDP

QCOUNT PROC                    ; BX = train -> AX = queue length
    MOV AX, 0
    MOV SI, [BX+QF]
QC_LOOP:
    CMP SI, 0
    JE QC_END
    INC AX
    MOV SI, [SI+KQ]
    JMP QC_LOOP
QC_END:
    RET
QCOUNT ENDP

; print ticket DI
SHOWTICKET PROC
    MOV color, 0Bh
    LEA SI, pPnr
    CALL PRINT
    MOV AX, [DI+KPNR]
    CALL PRINTNUM
    LEA SI, sDash
    CALL PRINT
    LEA SI, [DI+KNAM]
    CALL PRINT
    LEA SI, sDash
    CALL PRINT
    MOV AX, [DI+KTRN]
    CALL PRINTNUM
    LEA SI, sDash
    CALL PRINT
    LEA SI, [DI+KFROM]
    CALL PRINT
    LEA SI, sTo
    CALL PRINT
    LEA SI, [DI+KTO]
    CALL PRINT
    CALL NEWLINE
    LEA SI, sRs
    CALL PRINT
    MOV AX, [DI+KFARE]
    CALL PRINTNUM
    LEA SI, sDash
    CALL PRINT
    CMP WORD PTR [DI+KSTAT], 1
    JNE ST_2
    MOV color, 0Ah
    LEA SI, sConf
    CALL PRINTLN
    JMP ST_END
ST_2:
    CMP WORD PTR [DI+KSTAT], 2
    JNE ST_3
    MOV color, 0Eh
    LEA SI, sWtg
    CALL PRINT
    PUSH BX
    MOV AX, [DI+KTRN]
    CALL FINDTRAIN
    MOV SI, [BX+QF]
    MOV AX, 1
ST_POS:
    CMP SI, DI
    JE ST_GOT
    INC AX
    MOV SI, [SI+KQ]
    JMP ST_POS
ST_GOT:
    POP BX
    CALL PRINTNUM
    CALL NEWLINE
    JMP ST_END
ST_3:
    MOV color, 0Ch
    LEA SI, sCan
    CALL PRINTLN
ST_END:
    MOV color, 0Fh
    RET
SHOWTICKET ENDP

; ask PNR -> DI = ticket, CF=1 if not found
ASKPNR PROC
    LEA SI, pPnr
    CALL ASKNUM
    JC AP_NO
    MOV DI, kHead
AP_LOOP:
    CMP DI, 0
    JE AP_NO
    CMP [DI+KPNR], AX
    JE AP_YES
    MOV DI, [DI+KNEXT]
    JMP AP_LOOP
AP_YES:
    CLC
    RET
AP_NO:
    LEA SI, sNoPnr
    CALL ERROR
    STC
    RET
ASKPNR ENDP

STATUS PROC
    CALL ASKPNR
    JC SS_END
    CALL SHOWTICKET
SS_END:
    RET
STATUS ENDP

; ================= CANCEL, QUEUE, STACK =================
CANCEL PROC
    CALL ASKPNR
    JNC CN_1
    RET
CN_1:
    CMP WORD PTR [DI+KSTAT], 3
    JNE CN_2
    LEA SI, sAlr
    CALL ERROR
    RET
CN_2:
    MOV AX, [DI+KTRN]
    CALL FINDTRAIN             ; active tickets always have a train
    MOV WORD PTR [DI+KFEE], 0
    CMP WORD PTR [DI+KSTAT], 2
    JE CN_WAIT
    ; confirmed: refund 75 percent
    DEC WORD PTR [BX+TUSED]
    MOV AX, [DI+KFARE]
    MOV CX, 4
    MOV DX, 0
    DIV CX                     ; AX = 25 percent fee
    MOV [DI+KFEE], AX
    MOV DX, [DI+KFARE]
    SUB DX, AX                 ; DX = refund
    SUB revLo, DX
    SBB revHi, 0
    MOV AX, DX
    JMP CN_PUSH
CN_WAIT:                       ; unlink from queue, full refund
    MOV SI, [BX+QF]
    CMP SI, DI
    JNE CN_SEEK
    MOV AX, [DI+KQ]
    MOV [BX+QF], AX
    CMP AX, 0
    JNE CN_FULL
    MOV [BX+QR], AX
    JMP CN_FULL
CN_SEEK:
    CMP [SI+KQ], DI
    JE CN_CUT
    MOV SI, [SI+KQ]
    JMP CN_SEEK
CN_CUT:
    MOV AX, [DI+KQ]
    MOV [SI+KQ], AX
    CMP [BX+QR], DI
    JNE CN_FULL
    MOV [BX+QR], SI
CN_FULL:
    MOV AX, [DI+KFARE]
CN_PUSH:
    MOV WORD PTR [DI+KSTAT], 3
    MOV CX, top                ; push on cancel stack
    MOV [DI+KSTK], CX
    MOV top, DI
    PUSH AX
    LEA SI, sRef
    CALL PRINT
    POP AX
    CALL PRINTNUM
    CALL NEWLINE
    ; promote first waiting passenger (dequeue)
    MOV AX, [BX+TUSED]
    CMP AX, [BX+TCAP]
    JAE CN_END
    MOV DI, [BX+QF]
    CMP DI, 0
    JE CN_END
    MOV AX, [DI+KQ]
    MOV [BX+QF], AX
    CMP AX, 0
    JNE CN_PRO
    MOV [BX+QR], AX
CN_PRO:
    CALL CONFIRM
    LEA SI, sProm
    CALL PRINT
    MOV AX, [DI+KPNR]
    CALL PRINTNUM
    CALL NEWLINE
CN_END:
    RET
CANCEL ENDP

HISTORY PROC                   ; top to bottom = last cancelled first
    MOV DI, top
    CMP DI, 0
    JNE HS_LOOP
    LEA SI, sNone
    CALL PRINTLN
    RET
HS_LOOP:
    CMP DI, 0
    JE HS_END
    CALL SHOWTICKET
    MOV DI, [DI+KSTK]
    JMP HS_LOOP
HS_END:
    RET
HISTORY ENDP

UNDO PROC
    MOV DI, top
    CMP DI, 0
    JNE UN_1
    LEA SI, sNone
    CALL ERROR
    RET
UN_1:
    MOV AX, [DI+KTRN]
    CALL FINDTRAIN
    CMP BX, 0
    JNE UN_2
    LEA SI, sNoTr
    CALL ERROR
    RET
UN_2:
    MOV AX, [DI+KSTK]          ; pop
    MOV top, AX
    MOV AX, [DI+KFEE]
    SUB revLo, AX
    SBB revHi, 0
    CALL SEAT_OR_QUEUE
    LEA SI, sUndo
    CALL OKMSG
    CALL SHOWTICKET
    RET
UNDO ENDP

WAITLIST PROC
    CALL ASKTRAIN
    JC WL_END
    MOV DI, [BX+QF]
    CMP DI, 0
    JNE WL_LOOP
    LEA SI, sNone
    CALL PRINTLN
WL_END:
    RET
WL_LOOP:
    CMP DI, 0
    JE WL_END
    CALL SHOWTICKET
    MOV DI, [DI+KQ]
    JMP WL_LOOP
WAITLIST ENDP

STATS PROC
    MOV CX, 0
    MOV BX, tList
TS_T:
    CMP BX, 0
    JE TS_1
    INC CX
    MOV BX, [BX+TNEXT]
    JMP TS_T
TS_1:
    LEA SI, sTrs
    CALL PRINT
    MOV AX, CX
    CALL PRINTNUM
    CALL NEWLINE
    LEA SI, sCnf
    MOV DX, 1
    CALL COUNTSTAT
    LEA SI, sWts
    MOV DX, 2
    CALL COUNTSTAT
    LEA SI, sCns
    MOV DX, 3
    CALL COUNTSTAT
    LEA SI, sRev
    CALL PRINT
    CALL PRINTREV
    CALL NEWLINE
    RET
STATS ENDP

COUNTSTAT PROC                 ; SI = label, DX = status
    CALL PRINT
    MOV AX, 0
    MOV DI, kHead
CS_LOOP:
    CMP DI, 0
    JE CS_END
    CMP [DI+KSTAT], DX
    JNE CS_NEXT
    INC AX
CS_NEXT:
    MOV DI, [DI+KNEXT]
    JMP CS_LOOP
CS_END:
    CALL PRINTNUM
    CALL NEWLINE
    RET
COUNTSTAT ENDP

; ================= SCREEN =================
ANIMATE PROC
    PUSH BX
    CALL CLS
    MOV color, 0Eh
    LEA SI, sArr
    CALL PRINT
    MOV DH, 12
    MOV DL, 0
    CALL GOTOXY
    MOV color, 07h
    LEA SI, rail
    CALL PRINT
    MOV CX, 31
    MOV BL, 0
AN_LOOP:
    PUSH CX
    CALL FRAME
    MOV CX, 1                  ; about 0.1 second delay
    MOV DX, 86A0h
    MOV AH, 86h
    INT 15h
    POP CX
    INC BL
    LOOP AN_LOOP
    MOV DH, 14
    MOV DL, 0
    CALL GOTOXY
    MOV color, 0Fh
    POP BX
    RET
ANIMATE ENDP

FRAME PROC                     ; BL = column
    MOV color, 0Bh
    MOV DH, 8
    LEA SI, car1
    CALL DRAWAT
    LEA SI, car2
    CALL DRAWAT
    LEA SI, car3
    CALL DRAWAT
    LEA SI, car4
    CALL DRAWAT
    RET
FRAME ENDP

DRAWAT PROC                    ; row DH, column BL, then next row
    MOV DL, BL
    CALL GOTOXY
    CALL PRINT
    INC DH
    RET
DRAWAT ENDP

HEADER PROC
    CALL CLS
    MOV color, 0Eh
    LEA SI, mTitle
    CALL PRINTLN
    MOV color, 0Fh
    CALL NEWLINE
    RET
HEADER ENDP

ERROR PROC
    MOV color, 0Ch
    CALL PRINTLN
    MOV color, 0Fh
    RET
ERROR ENDP

OKMSG PROC
    MOV color, 0Ah
    CALL PRINTLN
    MOV color, 0Fh
    RET
OKMSG ENDP

WAITK PROC
    CALL NEWLINE
    LEA SI, pKey
    CALL PRINT
    MOV AH, 07h
    INT 21h
    CALL NEWLINE
    RET
WAITK ENDP

; ================= INPUT =================
ASK PROC                       ; SI = prompt, result in line (0 ended)
    PUSH AX
    PUSH BX
    PUSH DX
    CALL PRINT
    LEA DX, inBuf
    MOV AH, 0Ah
    INT 21h
    CALL NEWLINE
    MOV BL, inBuf+1
    MOV BH, 0
    MOV line[BX], 0
    POP DX
    POP BX
    POP AX
    RET
ASK ENDP

ASKNUM PROC                    ; SI = prompt -> AX, CF=1 if invalid
    PUSH BX
    PUSH CX
    PUSH DX
    CALL ASK
    MOV SI, OFFSET line
    MOV AX, 0
    CMP BYTE PTR [SI], 0
    JE NUM_BAD
    MOV BX, 10
NUM_LOOP:
    MOV CL, [SI]
    CMP CL, 0
    JE NUM_OK
    CMP CL, '0'
    JB NUM_BAD
    CMP CL, '9'
    JA NUM_BAD
    MUL BX
    CMP DX, 0
    JNE NUM_BAD
    SUB CL, '0'
    MOV CH, 0
    ADD AX, CX
    JC NUM_BAD
    INC SI
    JMP NUM_LOOP
NUM_OK:
    CLC
    JMP NUM_END
NUM_BAD:
    STC
NUM_END:
    POP DX
    POP CX
    POP BX
    RET
ASKNUM ENDP

MENUKEY PROC                   ; AX = choice, 99 if invalid
    CALL NEWLINE
    LEA SI, pChoice
    CALL ASKNUM
    JNC MK_END
    MOV AX, 99
MK_END:
    RET
MENUKEY ENDP

; ================= STRINGS =================
COPY PROC                      ; SI -> DI, at most 15 characters
    PUSH AX
    PUSH CX
    MOV CX, 15
CP_LOOP:
    LODSB
    CMP AL, 0
    JE CP_END
    STOSB
    LOOP CP_LOOP
CP_END:
    MOV AL, 0
    STOSB
    POP CX
    POP AX
    RET
COPY ENDP

SAME PROC                      ; compare SI and DI, ignore case, ZF=1 if equal
    PUSH AX
    PUSH SI
    PUSH DI
SM_LOOP:
    MOV AL, [SI]
    MOV AH, [DI]
    OR AX, 2020h
    CMP AL, AH
    JNE SM_END
    CMP BYTE PTR [SI], 0
    JE SM_END
    INC SI
    INC DI
    JMP SM_LOOP
SM_END:
    POP DI
    POP SI
    POP AX
    RET
SAME ENDP

; ================= OUTPUT =================
PUTC PROC                      ; AL in current color
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX
    PUSH AX
    CMP AL, 13
    JE PC_TTY
    CMP AL, 10
    JE PC_TTY
    MOV AH, 09h
    MOV BH, 0
    MOV BL, color
    MOV CX, 1
    INT 10h
PC_TTY:
    POP DX
    MOV AH, 02h
    INT 21h
    POP DX
    POP CX
    POP BX
    POP AX
    RET
PUTC ENDP

PRINT PROC                     ; 0 ended string at SI
    PUSH AX
    PUSH SI
PR_LOOP:
    MOV AL, [SI]
    CMP AL, 0
    JE PR_END
    CALL PUTC
    INC SI
    JMP PR_LOOP
PR_END:
    POP SI
    POP AX
    RET
PRINT ENDP

PRINTLN PROC
    CALL PRINT
    CALL NEWLINE
    RET
PRINTLN ENDP

NEWLINE PROC
    PUSH AX
    MOV AL, 13
    CALL PUTC
    MOV AL, 10
    CALL PUTC
    POP AX
    RET
NEWLINE ENDP

PRINTNUM PROC                  ; unsigned AX
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX
    MOV BX, 10
    MOV CX, 0
PN_DIV:
    MOV DX, 0
    DIV BX
    PUSH DX
    INC CX
    CMP AX, 0
    JNE PN_DIV
PN_OUT:
    POP AX
    ADD AL, '0'
    CALL PUTC
    LOOP PN_OUT
    POP DX
    POP CX
    POP BX
    POP AX
    RET
PRINTNUM ENDP

PRINTREV PROC                  ; 32-bit revHi:revLo
    MOV BX, 10
    MOV CX, 0
    MOV SI, revLo
    MOV DI, revHi
RV_DIV:
    MOV DX, 0
    MOV AX, DI
    DIV BX
    MOV DI, AX
    MOV AX, SI
    DIV BX
    MOV SI, AX
    PUSH DX
    INC CX
    MOV AX, SI
    OR AX, DI
    JNZ RV_DIV
RV_OUT:
    POP AX
    ADD AL, '0'
    CALL PUTC
    LOOP RV_OUT
    RET
PRINTREV ENDP

CLS PROC
    MOV AX, 0003h
    INT 10h
    RET
CLS ENDP

GOTOXY PROC                    ; DH row, DL column
    PUSH AX
    PUSH BX
    MOV AH, 02h
    MOV BH, 0
    INT 10h
    POP BX
    POP AX
    RET
GOTOXY ENDP

; ================= SAMPLE DATA =================
SEED PROC
    MOV AX, 101
    MOV CX, 2                  ; only 2 seats, to show the waiting list
    LEA SI, n1
    LEA DX, h1
    CALL NEWTRAIN
    MOV AX, 0
    LEA SI, c1
    CALL INSSTATION
    MOV AX, 900
    LEA SI, c2
    CALL INSSTATION
    MOV AX, 1200
    LEA SI, c3
    CALL INSSTATION
    MOV AX, 102
    MOV CX, 10
    LEA SI, n2
    LEA DX, h2
    CALL NEWTRAIN
    MOV AX, 0
    LEA SI, c3
    CALL INSSTATION
    MOV AX, 300
    LEA SI, c4
    CALL INSSTATION
    MOV AX, 450
    LEA SI, c2
    CALL INSSTATION
    RET
SEED ENDP

END MAIN
