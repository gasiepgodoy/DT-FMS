run('Tags_SIM_V0_1_20261120.m');
% Modelo alvo: o SIM por padrao. Para o TWIN, antes de rodar este script:
%   modelo_alvo = "FullFMS_TWIN_V0_1_7_R2025b";
if exist('modelo_alvo','var'), model_name = string(modelo_alvo); else, model_name = "FullFMS_SIM_V0_1_9_R2025b"; end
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
T1 = readtable("SimulatedVariables_Master.csv");
T2 = readtable("SimulatedVariables_Storage.csv");
T3 = readtable("SimulatedVariables_Robot.csv");
T4 = readtable("SimulatedVariables_Handling1.csv");
T5 = readtable("SimulatedVariables_Sorting.csv");
T6 = readtable("SimulatedVariables_Testing.csv");
T7 = readtable("SimulatedVariables_Distribution.csv");
T8 = readtable("SimulatedVariables_Handling2.csv");
T9 = readtable("SimulatedVariables_Processing.csv");

T = [T1;T2;T3;T4;T5;T6;T7;T8;T9];
Var1_limpo = string(erase(T.Var1,';ns'));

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
            u = opcua(ipW(i), opcPort, 'UseDiscoveryHostname', true);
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
load_system(model_name);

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

    if getSimulinkBlockHandle(blkW(i)) ~= -1 && getSimulinkBlockHandle(BUS_W(i)) ~= -1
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
% OPC UA Read (so no TWIN, que le os sinais REAIS): IDs dos nos pelo nome no servidor.
% Para cada bloco Read: Read -> BUS_xx (Bus Selector) -> MATLAB Function (u1..uN = nomes das variaveis).
% Le a submodelo da estacao no servidor (pastas -> variavel -> no "Value") e refaz o NodeList
% na ordem u1..uN e o OutputSignals do BUS_xx (Value_<id>). Se um nome nao existir, mantem o ID antigo.
blkR = find_system(model_name, 'SearchDepth', 1, 'MaskType', 'opcUARead');
for r = 1:numel(blkR)
    try
        ipR = regexp(get_param(blkR{r},'SelectedServer'), '\d+\.\d+\.\d+\.\d+', 'match', 'once');
        lhR = get_param(blkR{r},'LineHandles'); selR = get_param(lhR.Outport(1),'DstBlockHandle');
        lhS = get_param(selR,'LineHandles');   mfR  = get_param(lhS.Outport(1),'DstBlockHandle');
        cfg = find(sfroot,'-isa','Stateflow.EMChart','Path',getfullname(mfR));
        tok = regexp(cfg.Script, '(\<[A-Z]_\d\d_\w+)\s*=\s*(?:\w+\()?u(\d+)\)?;', 'tokens');
        nmR = strings(1, numel(tok));
        for k = 1:numel(tok), nmR(str2double(tok{k}{2})) = tok{k}{1}; end
        old = eval(get_param(blkR{r},'NodeList'));
        u = opcua(ipR, opcPort, 'UseDiscoveryHostname', true);
        setSecurityModel(u, 'None', 'None');
        connect(u);
        raiz = u.Namespace([u.Namespace.NamespaceIndex] ~= 0);
        ws = warning('off', 'all');
        n1 = findNodeByName(raiz, char(nmR(1)), '-once');
        topo = n1.Parent.Parent;  mpR = containers.Map;
        P = topo.Children;
        for f = 1:numel(P)
            V = P(f).Children;
            for v = 1:numel(V)
                C = V(v).Children;
                if isempty(C), continue; end
                c = C(strcmp({C.Name},'Value'));
                if ~isempty(c), mpR(V(v).Name) = [double(c(1).NamespaceIndex) double(c(1).Identifier)]; end
            end
        end
        warning(ws); disconnect(u);
        rows = strings(1, numel(nmR)); sels = strings(1, numel(nmR)); falt = strings(0);
        for k = 1:numel(nmR)
            if isKey(mpR, char(nmR(k))), nid = mpR(char(nmR(k)));
            else, nid = [str2double(old{k,3}) str2double(old{k,4})]; falt(end+1) = nmR(k); end %#ok<SAGROW>
            rows(k) = sprintf("'%d','Value','%d','%d','1'", k, nid(1), nid(2));
            sels(k) = "Value_" + nid(2);
        end
        set_param(blkR{r}, 'NodeList', "{ " + strjoin(rows, "; ") + " }");
        set_param(selR, 'OutputSignals', strjoin(sels, ','));
        fprintf('Read [%s] %s: %d nos pelo nome no servidor\n', get_param(blkR{r},'Name'), ipR, numel(nmR) - numel(falt));
        if ~isempty(falt), fprintf('ATENCAO: nao achados no servidor (ID antigo mantido): %s\n', strjoin(falt, ', ')); end
    catch ME
        fprintf('ATENCAO [%s]: Read nao reconfigurado (%s)\n', get_param(blkR{r},'Name'), ME.message);
    end
end
%==========================================================================
clear modelo_alvo   % volta ao padrao (SIM) na proxima execucao
