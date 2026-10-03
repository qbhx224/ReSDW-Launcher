using Mono.Cecil;
using Mono.Cecil.Cil;

namespace ReSDW.Launcher.Core;

/// <summary>
/// Full Mono.Cecil IL rewriter with transactional backup + atomic write + Cecil readback verification:
/// 1. Backs up pristine StardewValley.dll to StardewValley.dll.orig before rewriting.
/// 2. Adds [InternalsVisibleTo("ReSDW.Launcher")] if absent.
/// 3. Changes StardewValley.MainActivity.instance field type to our SMAPIActivity.
/// 4. Rewrites all locals, instance method calls, and non-static field accesses on
///    StardewValley.MainActivity across the entire StardewValley.dll onto SMAPIActivity.
/// 5. Writes to StardewValley.dll.new, atomically moves into place, and verifies via Cecil readback.
/// </summary>
public static class ActivityMemberRewriter
{
    public static int RewriteStardewAssembly(string stardewDllPath, Type hostActivityType)
    {
        using var resolver = new DefaultAssemblyResolver();
        resolver.AddSearchDirectory(PathsConfig.AssembliesDir);

        string hostAsmName = hostActivityType.Assembly.GetName().Name
            ?? throw new InvalidOperationException("Host assembly name is null");
        string hostDllPath = Path.Combine(PathsConfig.AssembliesDir, hostAsmName + ".dll");
        if (!File.Exists(hostDllPath))
            throw new FileNotFoundException($"Host assembly not extracted to AssembliesDir: {hostDllPath}", hostDllPath);

        string origPath = stardewDllPath + ".orig";
        string newPath = stardewDllPath + ".new";
        int rewrittenCount = 0;

        using (var hostAsm = AssemblyDefinition.ReadAssembly(hostDllPath, new ReaderParameters { AssemblyResolver = resolver }))
        {
            var hostTypeDef = hostAsm.MainModule.GetType(hostActivityType.FullName)
                ?? throw new InvalidOperationException($"Host type {hostActivityType.FullName} not found");

            using var gameAsm = AssemblyDefinition.ReadAssembly(stardewDllPath, new ReaderParameters
            {
                AssemblyResolver = resolver,
                ReadWrite = false,
                InMemory = true
            });
            var module = gameAsm.MainModule;

            var mainActivity = module.Types.FirstOrDefault(t => t.FullName == "StardewValley.MainActivity")
                ?? throw new InvalidOperationException("StardewValley.MainActivity not found in StardewValley.dll");

            var instanceField = mainActivity.Fields.FirstOrDefault(f => f.Name == "instance")
                ?? throw new InvalidOperationException("StardewValley.MainActivity.instance field not found");

            // Save pristine .orig backup when input is still un-rewritten
            if (instanceField.FieldType.FullName == "StardewValley.MainActivity")
            {
                File.Copy(stardewDllPath, origPath, overwrite: true);
            }

            // Inject [InternalsVisibleTo("ReSDW.Launcher")] if not already present
            EnsureInternalsVisibleTo(gameAsm, module, hostAsmName);

            var importedHost = module.ImportReference(hostTypeDef);
            instanceField.FieldType = importedHost;

            foreach (var type in module.GetTypes())
            {
                if (type.FullName == "StardewValley.MainActivity" ||
                    type.FullName.StartsWith("StardewValley.MainActivity/", StringComparison.Ordinal))
                {
                    continue;
                }

                foreach (var method in type.Methods.Where(m => m.HasBody))
                {
                    foreach (var variable in method.Body.Variables)
                    {
                        if (variable.VariableType.FullName == "StardewValley.MainActivity")
                        {
                            variable.VariableType = importedHost;
                        }
                    }

                    foreach (Instruction ins in method.Body.Instructions)
                    {
                        if (ins.Operand is MethodReference call &&
                            call.DeclaringType.FullName == "StardewValley.MainActivity" &&
                            call.HasThis)
                        {
                            var targetMethod = FindMethodInHierarchy(hostTypeDef, call);
                            if (targetMethod == null)
                                throw new InvalidOperationException($"Missing host method on SMAPIActivity: {call.FullName}");

                            ins.Operand = module.ImportReference(targetMethod);
                            rewrittenCount++;
                        }
                        else if (ins.Operand is FieldReference field &&
                                 field.DeclaringType.FullName == "StardewValley.MainActivity" &&
                                 field.Name != "instance")
                        {
                            var origDef = mainActivity.Fields.FirstOrDefault(f => f.Name == field.Name);
                            if (origDef != null && !origDef.IsStatic)
                            {
                                var targetField = hostTypeDef.Fields.FirstOrDefault(f =>
                                    f.Name == field.Name && !f.IsStatic && f.FieldType.FullName == field.FieldType.FullName);
                                if (targetField == null)
                                    throw new InvalidOperationException($"Missing host field on SMAPIActivity: {field.FullName}");

                                ins.Operand = module.ImportReference(targetField);
                                rewrittenCount++;
                            }
                        }
                    }
                }
            }

            if (File.Exists(newPath))
                File.Delete(newPath);
            gameAsm.Write(newPath);
        }

        // Atomic swap into place
        File.Move(newPath, stardewDllPath, overwrite: true);

        // Cecil readback verification
        try
        {
            VerifyRewrittenAssembly(stardewDllPath, hostActivityType.FullName!, resolver);
        }
        catch
        {
            if (File.Exists(origPath))
                File.Copy(origPath, stardewDllPath, overwrite: true);
            throw;
        }

        PathsConfig.AppendLauncherLog(
            $"ActivityMemberRewriter succeeded & verified: {rewrittenCount} member refs rewritten -> {hostActivityType.FullName}");
        return rewrittenCount;
    }

    private static void EnsureInternalsVisibleTo(AssemblyDefinition gameAsm, ModuleDefinition module, string friendAssemblyName)
    {
        bool exists = gameAsm.CustomAttributes.Any(a =>
            a.AttributeType.FullName == "System.Runtime.CompilerServices.InternalsVisibleToAttribute" &&
            a.ConstructorArguments.Count == 1 &&
            string.Equals(a.ConstructorArguments[0].Value as string, friendAssemblyName, StringComparison.Ordinal));
        if (exists) return;

        var attrCtor = typeof(System.Runtime.CompilerServices.InternalsVisibleToAttribute)
            .GetConstructor(new[] { typeof(string) });
        if (attrCtor == null) return;

        var attr = new CustomAttribute(module.ImportReference(attrCtor));
        attr.ConstructorArguments.Add(new CustomAttributeArgument(module.TypeSystem.String, friendAssemblyName));
        gameAsm.CustomAttributes.Add(attr);
    }

    private static void VerifyRewrittenAssembly(string stardewDllPath, string expectedHostFullName, DefaultAssemblyResolver resolver)
    {
        using var verifyAsm = AssemblyDefinition.ReadAssembly(stardewDllPath, new ReaderParameters
        {
            AssemblyResolver = resolver,
            ReadWrite = false
        });
        var ma = verifyAsm.MainModule.Types.FirstOrDefault(t => t.FullName == "StardewValley.MainActivity")
            ?? throw new InvalidOperationException("Verification failed: StardewValley.MainActivity missing");
        var inst = ma.Fields.FirstOrDefault(f => f.Name == "instance")
            ?? throw new InvalidOperationException("Verification failed: StardewValley.MainActivity.instance missing");
        if (!string.Equals(inst.FieldType.FullName, expectedHostFullName, StringComparison.Ordinal))
        {
            throw new InvalidOperationException(
                $"Verification failed: instance field type is '{inst.FieldType.FullName}', expected '{expectedHostFullName}'");
        }
    }

    private static MethodDefinition? FindMethodInHierarchy(TypeDefinition host, MethodReference call)
    {
        TypeDefinition? cur = host;
        while (cur != null)
        {
            var match = cur.Methods.FirstOrDefault(m =>
                m.Name == call.Name &&
                !m.IsStatic &&
                m.ReturnType.FullName == call.ReturnType.FullName &&
                m.Parameters.Select(p => p.ParameterType.FullName)
                    .SequenceEqual(call.Parameters.Select(p => p.ParameterType.FullName)));
            if (match != null) return match;
            try
            {
                cur = cur.BaseType?.Resolve();
            }
            catch
            {
                break;
            }
        }
        return null;
    }
}
