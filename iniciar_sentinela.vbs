' Inicia o Sentinela sem exibir janela de terminal.
' Roda o iniciar_sentinela.cmd em segundo plano e só mostra uma mensagem
' se algo falhar (com o caminho do log para consulta).
Option Explicit

Dim shell, fso, baseDir, cmdPath, logPath, rc

Set shell = CreateObject("WScript.Shell")
Set fso = CreateObject("Scripting.FileSystemObject")

baseDir = fso.GetParentFolderName(WScript.ScriptFullName)
cmdPath = baseDir & "\iniciar_sentinela.cmd"
logPath = baseDir & "\logs\iniciar_sentinela.log"

rc = shell.Run("""" & cmdPath & """", 0, True)

If rc <> 0 Then
    MsgBox "O Sentinela encontrou um problema ao iniciar." & vbCrLf & vbCrLf & _
           "Detalhes em:" & vbCrLf & logPath, _
           vbExclamation, "Sentinela"
End If
