% Connect_OPCUA_ReadWrite: configura os OPC UA Write (simuladas) e os OPC UA Read (reais) do mesmo modelo.
% Roda Connect_OPCUA_Write.m e depois Connect_OPCUA_Read.m (a logica fica so neles).
% Uso no TWIN (com os servidores no ar):
%   modelo_alvo = "FullFMS_TWIN_V0_1_7_R2025b";
%   run Connect_OPCUA_ReadWrite
connect_rw = true;          % os dois scripts nao limpam o modelo_alvo no meio
run('Connect_OPCUA_Write.m');
run('Connect_OPCUA_Read.m');
clear connect_rw modelo_alvo   % volta ao padrao (SIM) na proxima execucao

