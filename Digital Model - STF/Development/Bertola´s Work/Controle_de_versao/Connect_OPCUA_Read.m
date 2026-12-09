% Connect_OPCUA_Read: configura os blocos OPC UA Read do modelo (variaveis REAIS; so o TWIN tem Read).
% Mesma logica do Connect_OPCUA.m da sombra (Bertola): baixa o Variables.csv de cada estacao por SFTP,
% junta as 9 tabelas (Robot e Storage separadas, os dois no NODE .213) e monta o NodeList de cada
% OPC UA Read-<EST> e o OutputSignals do BUS_<EST> com os nomes do AllVariables (Tags_V0_4_20260221.m).
% Mudancas em relacao ao da sombra: modelo pela variavel modelo_alvo (com o model_name restaurado depois do
% load_system) e so configura os Read que existem no modelo (a TWIN 1.1 so tem HD1 e SORT).
%   Write: Connect_OPCUA_Write.m   |   os dois: Connect_OPCUA_ReadWrite.m
% Modelo alvo (antes de rodar):
%   modelo_alvo = "FullFMS_TWIN_V0_1_7_R2025b";
if exist('modelo_alvo','var'), model_name = string(modelo_alvo); else, model_name = "FullFMS_SIM_V0_1_9_R2025b"; end
% carrega o modelo ANTES de montar as variaveis: o PreLoadFcn carrega o BUS_CONFIG.mat, que traz variaveis
% antigas com os mesmos nomes (model_name, name2, T, ip, station, AllVariables...)
mdlAlvo = model_name; load_system(mdlAlvo); model_name = mdlAlvo;
run('Tags_V0_4_20260221.m');
load('Tags_OPCUA.mat');
key = 'C:\ssh_keys\MatOFI_lab_id_rsa';
localDir = pwd;

user = 'root';
ip = ["200.145.26.202", "200.145.26.213", "200.145.26.213", "200.145.26.203","200.145.26.204","200.145.26.205", "200.145.26.206", "200.145.26.207", "200.145.26.208"];
station = ["Master", "Robot", "Storage", "Handling1", "Sorting", "Testing","Distribution", "Handling2", "Processing"];

path3 = 'Variables_';
path4 = '.csv';
CSVLocal = path3 + station + path4;

name1 = model_name + "/OPC UA Read-";
name2 = ["MASTER", "NODE", "HD1", "SORT", "TEST", "DIST", "HD2", "PROC"];
blk = name1 + name2;

%==========================================================================
for i = 1:numel(ip)
    try
        s = sftp(ip(i), user, 'PrivateKeyFile', key);
        cd(s, "/root/ProjetoGemeo/AAS/" + station(i));
        mget(s, 'Variables.csv', localDir);
        close(s);
        fileOriginal = fullfile(localDir, 'Variables.csv');
        fileDestino  = fullfile(localDir, CSVLocal(i));
        if exist(fileOriginal, 'file')
            movefile(fileOriginal, fileDestino, 'f');
        end
        fprintf('Download concluído [%s]!\n', station(i));
    catch ME
        fprintf('Erro na estação [%s] (IP: %s): %s -> usando o %s que ja esta na pasta\n', station(i), ip(i), ME.message, CSVLocal(i));
    end
end

%==========================================================================
BUS_SLC = ["BUS_MASTER", "BUS_NODE", "BUS_HD1", "BUS_SORT", "BUS_TEST", ...
    "BUS_DIST", "BUS_HD2", "BUS_PROC"];
BUS_IN = model_name + "/" + BUS_SLC;

%==========================================================================
T1 = readtable("Variables_Master.csv");
T2 = readtable("Variables_Storage.csv");
T3 = readtable("Variables_Robot.csv");
T4 = readtable("Variables_Handling1.csv");
T5 = readtable("Variables_Sorting.csv");
T6 = readtable("Variables_Testing.csv");
T7 = readtable("Variables_Distribution.csv");
T8 = readtable("Variables_Handling2.csv");
T9 = readtable("Variables_Processing.csv");

T = [T1;T2;T3;T4;T5;T6;T7;T8;T9];
Var1_limpo = erase(T.Var1,';ns');

%==========================================================================
for i = 1:numel(AllVariables)

    % so os Read que existem neste modelo (TWIN 1.1: HD1 e SORT; TWIN 1.7: todos)
    if getSimulinkBlockHandle(blk(i)) == -1 || getSimulinkBlockHandle(BUS_IN(i)) == -1, continue; end

    NodeRows = strings(0);
    IdentRows = string(0);
    ns = 6;
    cnt = 1;

    for k = 1:numel(AllVariables{i})

        tags_secao = string(AllVariables{i}{k});
        if isempty(tags_secao), continue; end

        idx = ismember(Var1_limpo, tags_secao);
        Identifiers = T.Var3(idx);

        for l = 1:numel(Identifiers)
            NodeRows(cnt) = sprintf("'%d','Value','%d','%d','1'", ...
                                    cnt, ns, Identifiers(l));
            IdentRows(cnt) = sprintf("Value_%d", Identifiers(l));
            cnt = cnt + 1;
        end
    end

    NodeListStr = "{ " + strjoin(NodeRows,"; ") + " }";
    disp("=============="+name2(i)+"=================");
    disp(NodeListStr);
    disp(IdentRows);
    disp("==========================================");
    set_param(blk(i),'NodeList',NodeListStr);
    set_param(BUS_IN(i), 'OutputSignals', strjoin(IdentRows, ','));
    fprintf('Read [%s]: %d variaveis\n', name2(i), cnt - 1);
end
%==========================================================================
% modelo_alvo volta ao padrao (SIM) na proxima execucao; o ReadWrite limpa no fim
if ~exist('connect_rw','var'), clear modelo_alvo; end
