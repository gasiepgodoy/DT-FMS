% Connect_OPCUA_Write: configura os blocos OPC UA Write do modelo (variaveis SIMULADAS, SA_/SC_/SR_/SS_).
% Recria os buses B_Sim*/B_SIM_<srv> (BUS_CONFIG_SIM.mat), refaz o NodeList de cada Write pelo nome no
% servidor (None/None), o OutputSignals do BUS_SIM_<srv> e as linhas. Serve para o SIM e para o TWIN.
%   Read: Connect_OPCUA_Read.m   |   os dois: Connect_OPCUA_ReadWrite.m
% Modelo alvo: o SIM por padrao. Para o TWIN, antes de rodar:
%   modelo_alvo = "FullFMS_TWIN_V0_1_8_R2025b";
run('Tags_SIM_V0_1_20261120.m');
if exist('modelo_alvo','var'), model_name = string(modelo_alvo); else, model_name = "FullFMS_SIM_V0_1_9_R2025b"; end
% carrega o modelo ANTES de montar as variaveis: o PreLoadFcn carrega o BUS_CONFIG.mat, que traz variaveis
% antigas com os mesmos nomes (model_name, name2, T, ip, station...)
mdlAlvo = model_name; load_system(mdlAlvo); model_name = mdlAlvo;
key = 'C:\ssh_keys\MatOFI_lab_id_rsa';
localDir = pwd;
downloadCSV = true;

user = 'root';
ip = ["200.145.26.202", "200.145.26.213", "200.145.26.213", "200.145.26.203","200.145.26.204","200.145.26.205", "200.145.26.206", "200.145.26.207", "200.145.26.208"];

station = ["Master", "Robot", "Storage", "Handling1", "Sorting", "Testing","Distribution", "Handling2", "Processing"];

path3 = 'SimulatedVariables_';
path4= '.csv';
CSVLocal = path3 + station + path4;

name2 = ["MASTER", "NODE", "HD1", "SORT", "TEST", "DIST", "HD2", "PROC"];
blkW  = model_name + "/OPC UA Write-" + name2;
BUS_W = model_name + "/BUS_SIM_" + name2;
% TWIN V0_1_8 em diante: o OPC UA Write-<EST> fica dentro de um Enabled Subsystem (escreve so quando muda).
% Procura o bloco pelo nome em qualquer nivel; dentro de subsistema, as linhas sao refeitas por woc_rewire.
WOC = false(size(name2));
for i = 1:numel(name2)
    if getSimulinkBlockHandle(blkW(i)) == -1
        wf = find_system(char(model_name), 'LookUnderMasks','all', 'MaskType','opcUAWrite', 'Name', char("OPC UA Write-" + name2(i)));
        if ~isempty(wf), blkW(i) = string(wf{1}); WOC(i) = true; end
    end
end

%==========================================================================
if downloadCSV
    for i = 1:numel(ip)
        try
            s = sftp(ip(i), user, 'PrivateKeyFile', key);
            cd(s, "/root/ProjetoGemeo/AAS/" + station(i));
            mget(s, 'SimulatedVariables.csv', localDir);
            close(s);

            fileOriginal = fullfile(localDir, 'SimulatedVariables.csv');
            fileDestino  = fullfile(localDir, CSVLocal(i));
            if exist(fileOriginal, 'file')
                movefile(fileOriginal, fileDestino, 'f');
            end
            fprintf('Download concluído [%s]!\n', station(i));
        catch ME
            fprintf('Erro na estação [%s] (IP: %s): %s\n', station(i), ip(i), ME.message);
        end
    end
end

numericTags = "CartID|RT_Counter|RQ_Turns|Mag_Parts|RQ_MParts|RQ_Parts|TagID|UserData";

for i = 1:numel(AllVariablesSim)
    secNames = AllVariablesSimNames{i};
    stationElems = Simulink.BusElement.empty;

    for k = 1:numel(AllVariablesSim{i})
        tags = string(AllVariablesSim{i}{k});
        elems = Simulink.BusElement.empty;
        for l = 1:numel(tags)
            e = Simulink.BusElement;
            e.Name = char(tags(l));
            if ~isempty(regexp(tags(l), numericTags, 'once'))
                e.DataType = 'double';
            else
                e.DataType = 'boolean';
            end
            elems(end+1) = e;
        end
        b = Simulink.Bus;
        b.Elements = elems;
        assignin('base', "B_" + secNames(k), b);

        se = Simulink.BusElement;
        se.Name = char(secNames(k));
        se.DataType = char("Bus: B_" + secNames(k));
        stationElems(end+1) = se;
    end

    bs = Simulink.Bus;
    bs.Elements = stationElems;
    assignin('base', "B_SIM_" + name2(i), bs);
end

busList = evalin('base', 'who(''-regexp'', ''^B_Sim|^B_SIM_'')');
evalin('base', "save('BUS_CONFIG_SIM.mat', '" + strjoin(string(busList), "','") + "')");
fprintf('Bus objects salvos em BUS_CONFIG_SIM.mat (%d buses)\n', numel(busList));

%==========================================================================
% CSVs (so usados se nao der para ler os IDs do servidor). Sem o arquivo na pasta, pula com aviso:
% antes o readtable parava o script inteiro e os Write ficavam sem NodeList.
T = table();
for cst = ["Master","Storage","Robot","Handling1","Sorting","Testing","Distribution","Handling2","Processing"]
    fc = "SimulatedVariables_" + cst + ".csv";
    if exist(fc, 'file'), T = [T; readtable(fc)]; %#ok<AGROW>
    else, fprintf('ATENCAO: %s nao esta na pasta (so faz falta se o servidor nao responder)\n', fc); end
end
if isempty(T), Var1_limpo = strings(0); else, Var1_limpo = string(erase(T.Var1,';ns')); end

%==========================================================================
% IDs dos nos lidos direto do servidor OPC UA de cada estacao (V0_1_9):
% o SimulatedVariables.csv das estacoes ficou desatualizado depois que o AAS
% foi recriado (ex.: Distribution, 0 de 37 IDs certos em 02/12/2026).
% Para cada estacao: pastas Simulated_* -> variavel -> no "Value".
% Se nao conectar no servidor, usa o CSV (com aviso).
useServerIDs = true;
opcPort = 53880;
ipW = ["200.145.26.202","200.145.26.213","200.145.26.203","200.145.26.204", ...
       "200.145.26.205","200.145.26.206","200.145.26.207","200.145.26.208"];   % mesma ordem de name2
srvIDs = cell(1, numel(name2));
if useServerIDs
    for i = 1:numel(name2)
        try
            try, u = opcua(ipW(i), opcPort, 'UseDiscoveryHostname', true);
            catch, u = opcua(ipW(i), opcPort);   % servidor sem hostname na descoberta ("Client Host is empty"): usa o IP
            end
            setSecurityModel(u, 'None', 'None');   % mesma seguranca dos blocos OPC UA Write do modelo (None/None)
            connect(u);
            % busca so fora do ns=0 (o no "Server" de diagnostico do OPC UA gera avisos sem importancia)
            raiz = u.Namespace([u.Namespace.NamespaceIndex] ~= 0);
            ws = warning('off', 'all');
            F = findNodeByName(raiz, 'Simulated_', '-partial');
            warning(ws);
            mp = containers.Map('KeyType','char','ValueType','any');
            for f = 1:numel(F)
                V = F(f).Children;
                for v = 1:numel(V)
                    C = V(v).Children; c = C(strcmp({C.Name},'Value'));
                    if ~isempty(c), mp(V(v).Name) = {double(c(1).NamespaceIndex), double(c(1).Identifier), char(c(1).ServerDataType)}; end
                end
            end
            disconnect(u);
            srvIDs{i} = mp;
            fprintf('IDs do servidor [%s] %s: %d variaveis\n', name2(i), ipW(i), mp.Count);
        catch ME
            fprintf('ATENCAO [%s] %s: nao leu do servidor (%s) -> usando o CSV\n', name2(i), ipW(i), ME.message);
        end
    end
end

%==========================================================================

for i = 1:numel(AllVariablesSim)

    NodeRows = strings(0);
    SelRows  = strings(0);
    Missing  = strings(0);
    Skipped  = strings(0);
    ns = 6;
    cnt = 1;
    secNames = AllVariablesSimNames{i};

    for k = 1:numel(AllVariablesSim{i})

        tags_secao = string(AllVariablesSim{i}{k});
        if isempty(tags_secao), continue; end

        for l = 1:numel(tags_secao)
            if ~isempty(srvIDs{i})
                if ~isKey(srvIDs{i}, char(tags_secao(l)))
                    Missing(end+1) = tags_secao(l);
                    continue;
                end
                nid = srvIDs{i}(char(tags_secao(l)));
                % o modelo so manda boolean/double: no Value do tipo String (valueType errado
                % no AAS) faria o Write parar com "Conversion to char from logical" -> fica fora
                if ~any(strcmp(nid{3}, {'Boolean','Double','Float','Int16','Int32','Int64','UInt16','UInt32','UInt64','Byte','SByte'}))
                    Skipped(end+1) = tags_secao(l) + " (" + string(nid{3}) + ", i=" + nid{2} + ")";
                    continue;
                end
                NodeRows(cnt) = sprintf("'%d','Value','%d','%d','1'", cnt, nid{1}, nid{2});
            else
                idx = find(Var1_limpo == tags_secao(l), 1);
                if isempty(idx)
                    Missing(end+1) = tags_secao(l);
                    continue;
                end
                NodeRows(cnt) = sprintf("'%d','Value','%d','%d','1'", ...
                                        cnt, ns, T.Var3(idx));
            end
            SelRows(cnt)  = secNames(k) + "." + tags_secao(l);
            cnt = cnt + 1;
        end
    end

    NodeListStr = "{ " + strjoin(NodeRows,"; ") + " }";
    disp("=============="+name2(i)+"=================");
    disp(NodeListStr);
    disp(SelRows);
    if ~isempty(Missing)
        fprintf('ATENÇÃO: %d tags simuladas não encontradas nos CSVs (ficaram fora do Write):\n', numel(Missing));
        disp(Missing);
    end
    if ~isempty(Skipped)
        fprintf('ATENÇÃO: %d tags com Value de tipo nao booleano/numerico no servidor (corrigir o valueType no AAS); ficaram fora do Write:\n', numel(Skipped));
        disp(Skipped');
    end
    disp("==========================================");

    if isempty(NodeRows), continue; end

    if getSimulinkBlockHandle(blkW(i)) ~= -1
        set_param(blkW(i), 'NodeList', NodeListStr);
    else
        fprintf('Bloco não existe ainda: %s\n', blkW(i));
    end
    if getSimulinkBlockHandle(BUS_W(i)) ~= -1
        set_param(BUS_W(i), 'OutputSignals', strjoin(SelRows, ','));
    else
        fprintf('Bloco não existe ainda: %s\n', BUS_W(i));
    end

    if WOC(i) && getSimulinkBlockHandle(BUS_W(i)) ~= -1
        woc_rewire(model_name, BUS_W(i), blkW(i), name2(i));   % Enabled Subsystem + DTC/Mux/Detect Change
    elseif getSimulinkBlockHandle(blkW(i)) ~= -1 && getSimulinkBlockHandle(BUS_W(i)) ~= -1
        phW = get_param(blkW(i), 'PortHandles');
        phS = get_param(BUS_W(i), 'PortHandles');
        for k = 1:numel(phW.Inport)
            ln = get_param(phW.Inport(k), 'Line');
            if ln ~= -1, delete_line(ln); end
        end
        for k = 1:numel(phS.Outport)
            ln = get_param(phS.Outport(k), 'Line');
            if ln ~= -1, delete_line(ln); end
        end
        for k = 1:min(numel(phS.Outport), numel(phW.Inport))
            add_line(model_name, phS.Outport(k), phW.Inport(k), 'autorouting', 'smart');
        end
    end
end
%==========================================================================
% modelo_alvo volta ao padrao (SIM) na proxima execucao; o ReadWrite limpa no fim
if ~exist('connect_rw','var'), clear modelo_alvo; end

%==========================================================================
% woc_rewire: religa uma estacao com "Write so quando muda" (TWIN V0_1_8):
%   BUS_SIM_<EST> --(N)--> entradas do Enabled Subsystem --> OPC UA Write-<EST> (dentro)
%   BUS_SIM_<EST> --(N)--> Data Type Conversion (double) --> Mux --> (DTC) --> Detect Change --> OR (+ Step) --> Enable
% O Mux e achado voltando pela porta Enable (Enable <- OR <- Detect Change <- Mux). As DTC antigas sao
% apagadas e recriadas com o N atual (N = numero de sinais do BUS_SIM = linhas do NodeList).
%==========================================================================
function woc_rewire(mdl, bus, wr, est)
mdl = char(mdl); bus = char(bus); wr = char(wr); est = char(est);
ws  = get_param(wr, 'Parent');                      % Enabled Subsystem
phB = get_param(bus, 'PortHandles'); N = numel(phB.Outport);
phS = get_param(ws, 'PortHandles');

% --- acha o Mux: Enable <- OR <- Detect Change <- (DTC) <- Mux
mux = -1;
if ~isempty(phS.Enable) && get_param(phS.Enable, 'Line') ~= -1
    orB = get_param(get_param(phS.Enable,'Line'), 'SrcBlockHandle');
    phO = get_param(orB, 'PortHandles');
    for p = phO.Inport
        l = get_param(p, 'Line'); if l == -1, continue; end
        dc = get_param(l, 'SrcBlockHandle'); phD = get_param(dc, 'PortHandles');
        if isempty(phD.Inport), continue; end
        l2 = get_param(phD.Inport(1), 'Line'); if l2 == -1, continue; end
        cand = get_param(l2, 'SrcBlockHandle');
        while strcmp(get_param(cand, 'BlockType'), 'DataTypeConversion')   % DTC (double) entre Mux e Detect Change
            phC = get_param(cand, 'PortHandles'); l3 = get_param(phC.Inport(1), 'Line');
            if l3 == -1, break; end
            cand = get_param(l3, 'SrcBlockHandle');
        end
        if strcmp(get_param(cand, 'BlockType'), 'Mux'), mux = cand; break; end
    end
end
if mux == -1
    fprintf('ATENCAO [%s]: nao achei o Mux da deteccao de mudanca (Enable <- OR <- Detect Change <- Mux); so religo BUS_SIM -> Enabled Subsystem.\n', est);
end

% --- apaga as linhas que saem do BUS_SIM e as DTC antigas que alimentam o Mux
for p = phB.Outport
    l = get_param(p, 'Line'); if l ~= -1, delete_line(l); end
end
if mux ~= -1
    phM = get_param(mux, 'PortHandles');
    for p = phM.Inport
        l = get_param(p, 'Line'); if l == -1, continue; end
        src = get_param(l, 'SrcBlockHandle'); delete_line(l);
        if strcmp(get_param(src, 'BlockType'), 'DataTypeConversion'), delete_block(src); end
    end
    set_param(mux, 'Inputs', num2str(N));
end

% --- dentro do Enabled Subsystem: N Inports -> OPC UA Write
phW = get_param(wr, 'PortHandles');
for p = phW.Inport
    l = get_param(p, 'Line'); if l ~= -1, delete_line(l); end
end
ib = find_system(ws, 'SearchDepth',1, 'BlockType','Inport');
pn = cellfun(@(b) str2double(get_param(b,'Port')), ib);
[~, o] = sort(pn); ib = ib(o);
for k = numel(ib):-1:N+1, delete_block(ib{k}); end   % sobra
ib = ib(1:min(N, numel(ib)));
pw = get_param(wr, 'Position');
for k = numel(ib)+1:N                                   % falta
    y = pw(2) + 10 + 22*(k-1);
    h = add_block('simulink/Sources/In1', [ws '/In_' num2str(k)], 'MakeNameUnique','on', ...
        'Position', [pw(1)-220 y pw(1)-190 y+14]);
    ib{k} = getfullname(h);
end
for k = 1:min(N, numel(phW.Inport))
    phI = get_param(ib{k}, 'PortHandles');
    add_line(ws, phI.Outport(1), phW.Inport(k), 'autorouting','on');
end

% --- nivel de cima: BUS_SIM -> Enabled Subsystem e -> DTC -> Mux
phS = get_param(ws, 'PortHandles');
if mux ~= -1, pm = get_param(mux, 'Position'); phM = get_param(mux, 'PortHandles'); end
for k = 1:N
    if k <= numel(phS.Inport), add_line(mdl, phB.Outport(k), phS.Inport(k), 'autorouting','smart'); end
    if mux ~= -1
        y = pm(2) + (pm(4)-pm(2))*(k-0.5)/N;
        h = add_block('simulink/Signal Attributes/Data Type Conversion', [mdl '/DTC_' est '_' num2str(k)], ...
            'MakeNameUnique','on', 'OutDataTypeStr','double', 'ShowName','off', ...
            'Position', [pm(1)-110 y-7 pm(1)-50 y+7]);
        phT = get_param(h, 'PortHandles');
        add_line(mdl, phB.Outport(k), phT.Inport(1), 'autorouting','smart');
        add_line(mdl, phT.Outport(1), phM.Inport(k), 'autorouting','smart');
    end
end
fprintf('[%s] Write so quando muda: %d sinais religados (Enabled Subsystem e Detect Change)\n', est, N);
end
